"""Per-device anomaly detection on Zeek conn.log with Isolation Forest.

  experiment: offline tests on collected logs (static model, rolling retrain,
              poisoning test, comparison with Zeek rule alerts)
  live:       score each finished window and write alerts for the responder
"""
import argparse
import csv
import json
import os
import time
from collections import defaultdict
from pathlib import Path

import numpy as np
from sklearn.ensemble import IsolationForest

WINDOW = int(os.environ.get("WINDOW_SECONDS", "60"))   # length of one window
ROLLING = int(os.environ.get("ROLLING_WINDOWS", "20"))  # windows kept for retraining
MIN_WINDOWS = 10   # windows a device needs before it gets its own model
MARGIN = 0.02      # how far below the lowest training score counts as an anomaly
JITTER = float(os.environ.get("JITTER", "0.05"))  # noise added to training copies, 0 = off
COPIES = 5         # noisy copies of each training window
FEATURES = ["connections", "bytes_sent", "bytes_received", "destinations", "ports"]
NOTICE_FIELDS = ["ts", "uid", "id.orig_h", "id.orig_p", "id.resp_h", "id.resp_p", "fuid",
                 "file_mime_type", "file_desc", "proto", "note", "msg", "sub", "src"]


def read_log(paths):
    """Yield rows of Zeek TSV logs as dictionaries."""
    for path in paths:
        try:
            lines = Path(path).read_text().splitlines()
        except FileNotFoundError:
            continue
        fields = []
        for line in lines:
            if line.startswith("#fields"):
                fields = line.split("\t")[1:]
            elif line and not line.startswith("#"):
                yield dict(zip(fields, line.split("\t")))


def number(text):
    return 0.0 if text in ("-", "(empty)", "") else float(text)


def build_windows(paths):
    """Return {(device, window start): [features]} from TCP connections."""
    groups = defaultdict(list)
    for row in read_log(paths):
        if row.get("proto") != "tcp":
            continue
        start = int(float(row["ts"]) // WINDOW * WINDOW)
        groups[(row["id.orig_h"], start)].append(row)
    return {key: [len(rows),
                  sum(number(r["orig_bytes"]) for r in rows),
                  sum(number(r["resp_bytes"]) for r in rows),
                  len({r["id.resp_h"] for r in rows}),
                  len({r["id.resp_p"] for r in rows})]
            for key, rows in groups.items()}


class Detector:
    """One Isolation Forest per device."""

    def __init__(self, training):
        by_device = defaultdict(list)
        for (device, _), features in training.items():
            by_device[device].append(features)
        self.models = {}
        for device, rows in by_device.items():
            if len(rows) < MIN_WINDOWS:
                continue
            x = np.log1p(np.array(rows))        # log scale so bytes do not dominate
            if JITTER > 0:
                # Identical windows give the trees nothing to split on, so every
                # window scores the same. Small noise on extra copies fixes that.
                rng = np.random.default_rng(0)
                x = np.vstack([x] + [x + rng.normal(0, JITTER, x.shape) for _ in range(COPIES)])
            forest = IsolationForest(n_estimators=100, random_state=0).fit(x)
            threshold = forest.score_samples(x).min() - MARGIN
            self.models[device] = (forest, threshold)

    def score(self, device, features):
        """Return (score, label). Label is NEW, ANOMALY or normal."""
        if device not in self.models:
            return None, "NEW"
        forest, threshold = self.models[device]
        score = float(forest.score_samples(np.log1p([features]))[0])
        return score, "ANOMALY" if score < threshold else "normal"


def read_periods(path):
    with open(path) as f:
        return [(name, int(float(a)), int(float(b))) for name, a, b in csv.reader(f)]


def period_of(start, periods):
    for name, a, b in periods:
        if a <= start and start + WINDOW <= b:
            return name
    return None


def experiment(args):
    periods = read_periods(args.periods)
    windows = {k: v for k, v in build_windows(args.conn).items() if period_of(k[1], periods)}
    baseline = {k: v for k, v in windows.items() if period_of(k[1], periods) == "baseline"}
    test = sorted((k for k in windows if k not in baseline), key=lambda k: k[1])
    starts = {name: a for name, a, _ in periods}
    target = {"exfil-1": args.target, "exfil-2": args.target}
    report = {"window_seconds": WINDOW, "baseline_windows": len(baseline)}

    # 1. Static model trained once on the clean baseline.
    static = Detector(baseline)
    report["devices_with_models"] = sorted(static.models)
    report["static"] = summarise(test, windows, periods, target, starts,
                                 {k: static.score(k[0], windows[k]) for k in test})

    # 2. Rolling retrain every window, with and without excluding flagged windows.
    labels = {"naive": {k: "normal" for k in baseline}, "excluding": {k: "normal" for k in baseline}}
    results = {"naive": {}, "excluding": {}}
    for start in sorted({k[1] for k in test}):
        for mode in results:
            recent = {k: v for k, v in windows.items()
                      if start - ROLLING * WINDOW <= k[1] < start
                      and (mode == "naive" or labels[mode].get(k) != "ANOMALY")}
            model = Detector(recent)
            for key in (k for k in test if k[1] == start):
                results[mode][key] = model.score(key[0], windows[key])
                labels[mode][key] = results[mode][key][1]
    for mode in results:
        report[f"rolling_{mode}"] = summarise(test, windows, periods, target, starts, results[mode])

    # 3. When did the new device stop being NEW under the rolling model?
    new_dev = [k for k in test if k[0] == args.new_device]
    first_seen = min((k[1] for k in new_dev), default=None)
    learned = [k[1] for k in sorted(new_dev, key=lambda k: k[1])
               if results["excluding"][k][1] == "normal"]
    report["new_device"] = {
        "device": args.new_device,
        "windows_seen": len(new_dev),
        "windows_flagged_new": sum(results["excluding"][k][1] == "NEW" for k in new_dev),
        "windows_flagged_anomaly": sum(results["excluding"][k][1] == "ANOMALY" for k in new_dev),
        "minutes_until_normal": round((learned[0] - first_seen) / 60, 1) if learned else None,
    }

    # 4. Zeek rule alerts in each period, for comparison.
    rules = defaultdict(list)
    for row in read_log(args.notice):
        name = period_of(int(float(row["ts"])) // WINDOW * WINDOW, periods)
        if name:
            rules[name].append(f"{row['note']} {row.get('src', '-')}")
    report["rule_alerts"] = {name: rules.get(name, []) for name, _, _ in periods}

    Path(args.out).write_text(json.dumps(report, indent=2))
    print_summary(report, args.target)


def print_summary(report, target):
    print(f"Window {report['window_seconds']}s, jitter {JITTER}, baseline windows {report['baseline_windows']}")
    print(f"Device models: {', '.join(report['devices_with_models'])}")
    for model in ("static", "rolling_naive", "rolling_excluding"):
        print(f"\n[{model}] labels for {target} and the new device")
        for key, counts in report[model]["labels"].items():
            if target in key or report["new_device"]["device"] in key:
                print(f"  {key:<28} {counts}")
        print(f"  first alert, seconds after start: {report[model]['first_alert_seconds_after_start'] or 'none'}")
    other = {k: v for k, v in report["static"]["labels"].items()
             if target not in k and report["new_device"]["device"] not in k and "ANOMALY" in v}
    print(f"\n[static] anomalies on other devices: {other or 'none'}")
    print(f"\nNew device: {report['new_device']}")
    print("\nZeek rule alerts per period:")
    for name, alerts in report["rule_alerts"].items():
        print(f"  {name:<12} {alerts or 'none'}")


def summarise(test, windows, periods, target, starts, results):
    """Count labels per period and device, plus detection delay for target devices."""
    table = defaultdict(lambda: defaultdict(int))
    delay = {}
    for key in test:
        name = period_of(key[1], periods)
        table[f"{name} {key[0]}"][results[key][1]] += 1
        if target.get(name) == key[0] and results[key][1] == "ANOMALY" and name not in delay:
            delay[name] = key[1] + WINDOW - starts[name]
    return {"labels": {k: dict(v) for k, v in sorted(table.items())},
            "first_alert_seconds_after_start": delay}


def live(args):
    """Train on the baseline period, then score each finished window."""
    periods = read_periods(args.periods)
    baseline = {k: v for k, v in build_windows(args.train_conn or args.conn).items()
                if period_of(k[1], periods) == "baseline"}
    detector = Detector(baseline)
    out = Path(args.alerts)
    out.parent.mkdir(parents=True, exist_ok=True)
    if not out.exists():
        out.write_text("#separator \\x09\n#fields\t" + "\t".join(NOTICE_FIELDS) + "\n")
    print(f"Live scoring: {len(detector.models)} device models, window {WINDOW}s", flush=True)
    while True:
        now = time.time()
        finished = int(now // WINDOW * WINDOW) - WINDOW
        time.sleep(max(0, finished + 2 * WINDOW + args.lag - now))  # wait for Zeek to log
        for (device, start), features in sorted(build_windows(args.conn).items()):
            if start != finished + WINDOW:
                continue
            score, label = detector.score(device, features)
            print(f"{time.strftime('%H:%M:%S')} window {time.strftime('%H:%M:%S', time.localtime(start))} "
                  f"{device} {label} score={score} {dict(zip(FEATURES, features))}", flush=True)
            if label == "ANOMALY":
                row = ["-"] * len(NOTICE_FIELDS)
                row[0] = f"{time.time():.6f}"
                row[10] = "AI::Anomaly"
                row[11] = f"Unusual traffic from {device} in window starting {start}"
                row[13] = device
                with out.open("a") as f:
                    f.write("\t".join(row) + "\n")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    sub = parser.add_subparsers(dest="mode", required=True)
    e = sub.add_parser("experiment")
    e.add_argument("--conn", nargs="+", required=True)
    e.add_argument("--notice", nargs="*", default=[])
    e.add_argument("--periods", required=True)
    e.add_argument("--target", default="10.10.20.20")
    e.add_argument("--new-device", default="10.10.20.22")
    e.add_argument("--out", default="ai-report.json")
    l = sub.add_parser("live")
    l.add_argument("--conn", nargs="+", required=True)
    l.add_argument("--periods", required=True)
    l.add_argument("--alerts", required=True)
    l.add_argument("--train-conn", nargs="+", help="logs holding the baseline period")
    l.add_argument("--lag", type=int, default=20)
    a = parser.parse_args()
    experiment(a) if a.mode == "experiment" else live(a)
