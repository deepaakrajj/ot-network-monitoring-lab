"""Check email headers and recommend deliver, review, or quarantine.

Reads header-only text files. Trusts only Authentication-Results headers
added by our own mail server (TRUSTED_SERVER), because a sender can add
fake ones.
"""
import re
import sys
from email.parser import HeaderParser
from email.utils import parseaddr
from pathlib import Path

TRUSTED_SERVER = "mx.plant-ops.example"


def domain_of(header_value):
    """Return the domain part of an address header, lower case."""
    address = parseaddr(header_value or "")[1]
    return address.rpartition("@")[2].lower() if "@" in address else ""


def auth_results(headers):
    """Read spf, dkim, dmarc results from our server's header only."""
    results = {"spf": "missing", "dkim": "missing", "dmarc": "missing"}
    for value in headers.get_all("Authentication-Results", []):
        server = value.split(";", 1)[0].strip().lower()
        if server != TRUSTED_SERVER:
            continue  # added by someone else, ignore it
        for method, result in re.findall(r"\b(spf|dkim|dmarc)=(\w+)", value, re.I):
            results[method.lower()] = result.lower()
        break  # only the first header from our server counts
    return results


def check(path):
    headers = HeaderParser().parse(path.open(encoding="utf-8"))
    auth = auth_results(headers)
    from_domain = domain_of(headers["From"])
    reply_domain = domain_of(headers["Reply-To"])

    reasons, score = [], 0
    if auth["dmarc"] in ("fail", "missing", "none"):
        score += 3
        reasons.append(f"DMARC {auth['dmarc']}: sender domain not proven")
    if auth["dmarc"] != "pass" and auth["spf"] != "pass":
        score += 1
        reasons.append(f"SPF {auth['spf']}: sending server not approved")
    if auth["dmarc"] != "pass" and auth["dkim"] != "pass":
        score += 1
        reasons.append(f"DKIM {auth['dkim']}: no valid signature")
    if auth["dmarc"] == "pass" and auth["spf"] != "pass":
        reasons.append(f"Info: SPF {auth['spf']} but DMARC passed through DKIM, usual for forwarded mail")
    if reply_domain and reply_domain != from_domain:
        score += 2
        reasons.append(f"Reply-To domain {reply_domain} differs from From domain {from_domain}")
    fake = [v for v in headers.get_all("Authentication-Results", [])
            if v.split(";", 1)[0].strip().lower() != TRUSTED_SERVER]
    if fake:
        score += 1
        reasons.append("Authentication-Results header from an untrusted server was ignored")

    if score >= 3:
        verdict, action = "MALICIOUS-LIKELY", "QUARANTINE"
    elif score >= 1:
        verdict, action = "SUSPICIOUS", "HOLD FOR REVIEW"
    else:
        verdict, action = "CLEAN", "DELIVER"

    print(f"File:     {path.name}")
    print(f"Subject:  {headers['Subject']}")
    print(f"From:     {from_domain}   Reply-To: {reply_domain or '-'}")
    print(f"Auth:     spf={auth['spf']} dkim={auth['dkim']} dmarc={auth['dmarc']}")
    print(f"Verdict:  {verdict} (score {score})")
    print(f"Action:   {action}")
    for reason in reasons or ["All checks passed and addresses match"]:
        print(f"  - {reason}")
    print()
    return verdict


if __name__ == "__main__":
    files = sorted(Path(p) for p in sys.argv[1:])
    if not files:
        sys.exit("Usage: python check_headers.py <header files>")
    for f in files:
        check(f)
