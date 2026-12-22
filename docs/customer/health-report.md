# Network health report

**Site:** Main plant and Site B pump station (lab)
**Period:** 21-22 December 2026
**Prepared by:** Deepak Raj Vinoj Rajishree
**Overall status:** Healthy. All 27 automatic checks passed on 22 December at 13:31.

## In short

The office network is now separated from the plant controllers, so a compromised office computer cannot reach them directly. Office staff still see live plant data, but only through one approved data server that sits between the two networks. While the lab runs, two monitoring sensors record all traffic on both sides, and they raised an alert for every test we ran. During setup we also found and fixed three problems: a sensor that was missing most heavy traffic, a false alarm from planned maintenance, and a learning-based monitor that at first flagged nothing.

## What is protected

| Area | Status |
|---|---|
| Office computers reaching plant controllers | Blocked. Tested and confirmed |
| Office staff seeing plant data | Working, through the approved data server only |
| Site B pump station | Connected through an encrypted link. Outsiders on that link see only scrambled data |
| Internet access from plant equipment | None |
| Monitoring | Two sensors running, missing 0% of traffic at last check |

## What we tested

| Test | Result |
|---|---|
| Someone in the office searching for plant equipment | Alert in 2 seconds |
| An unknown device plugged into the plant network | Alert in under 1 second |
| An unknown device trying to change a controller setting | Alert in under 1 second |
| A plant computer quietly sending data out (no standard rule covers this) | Learning-based monitor caught it within about 1 minute, every time |
| Automatic blocking | Blocked the test office computer within a second of the alert. Plant operator screens kept working |

All tests used harmless traffic inside the lab. No setting on the plant controllers was changed.

## Problems found and fixed

| Problem | Effect | Fixed |
|---|---|---|
| A sensor was missing 90% of heavy traffic | Could have missed real activity | Yes. Now 0% missed |
| A planned maintenance test raised a false alarm | Wasted time for staff | Yes. Maintenance addresses are now recorded |
| The learning-based monitor at first flagged nothing | Gave false confidence | Yes. Now catches every test |

Full details are in the support tickets (8 in total).

## Decisions for you

1. **Automatic blocking is off by default.** It only alerts. We recommend keeping it that way for plant equipment, because a wrong block could cut operators off from the process.
2. **Operator screens can never be blocked automatically.** If one behaves strangely, a person must act. We recommend a short written procedure for who is called and what they do.
3. **Two plant devices talking only to each other cannot be blocked by the firewall.** The sensors will still see it. Blocking that would need managed network switches.

## Next steps

| When | Action |
|---|---|
| Weekly | Run the health check and review alerts |
| Next month | Record at least one week of normal traffic so the learning-based monitor reflects shift changes |
| Before any new device is added | Add it to the device list first, to avoid false alarms |
