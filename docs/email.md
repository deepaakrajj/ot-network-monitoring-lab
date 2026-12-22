# Email header checker

`email/check_headers.py` reads header-only files and recommends deliver, hold for review, or quarantine, with reasons.

All samples use fictional `.example` domains. They contain no real people, companies, or message bodies.

## Checks

| Check | Meaning | Score |
|---|---|---|
| DMARC fail, none, or missing | The From domain was not proven | +3 |
| SPF not pass (only when DMARC failed) | Sending server not approved for the domain | +1 |
| DKIM not pass (only when DMARC failed) | No valid signature | +1 |
| Reply-To domain differs from From domain | Replies go somewhere else | +2 |
| Authentication-Results from an untrusted server | Possible fake "pass" added by the sender | +1 |

Only `Authentication-Results` headers added by our own server (`mx.plant-ops.example`) are trusted.

When DMARC passes, an SPF fail is shown as information only, because forwarding breaks SPF but not DKIM.

| Score | Verdict | Recommendation |
|---|---|---|
| 0 | CLEAN | Deliver |
| 1-2 | SUSPICIOUS | Hold for review |
| 3 or more | MALICIOUS-LIKELY | Quarantine |

## Results

| Sample | Verdict | Action | Main reason |
|---|---|---|---|
| Daily tank level report | CLEAN (0) | Deliver | All checks passed |
| Vendor "updated bank details" | SUSPICIOUS (2) | Hold for review | Reply-To goes to a different domain |
| "Urgent PLC firmware update" | MALICIOUS-LIKELY (8) | Quarantine | DMARC fail, Reply-To mismatch, fake pass header ignored |
| Forwarded safety bulletin | CLEAN (0) | Deliver | SPF fail, but DMARC passed through DKIM |

Evidence: `docs/evidence/06-email.txt`

## Run it

```bash
docker run --rm -v "$PWD/email:/email:ro" ot-lab-device \
  sh -c 'python -I /email/check_headers.py /email/samples/*.eml'
```

## Limits

- Headers only. It does not read message bodies, links, or attachments.
- It trusts the receiving server's SPF, DKIM, and DMARC results and does not check them itself.
- A lookalike domain that passes DMARC and has no Reply-To would score CLEAN.
