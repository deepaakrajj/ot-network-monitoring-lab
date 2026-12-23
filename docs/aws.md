# AWS: VPC, security groups, Flow Logs, detection

Template: `aws/vpc-lab.yml` (CloudFormation). Detection: `aws/detect.sh`. Region: us-east-2.

## Design

| Part | Setting |
|---|---|
| VPC | 10.20.0.0/16 |
| Public subnet | 10.20.1.0/24, route to an internet gateway |
| Private subnet | 10.20.2.0/24, no route out |
| NAT Gateway | None, to keep cost near zero |
| Servers | 2 x t3.micro, no public IP addresses |
| Client security group | No inbound. Outbound TCP only to the private subnet |
| Server security group | Inbound TCP 8080 from the client security group only |
| Flow Logs | Whole VPC, all traffic, 60 s aggregation, kept 1 day |

The client connects to the server on 8080 (allowed) and on 502 (not allowed) every 15 seconds, so Flow Logs record both ACCEPT and REJECT.

## Results (2026-12-22, times in MST)

The stack was deployed twice. Both runs raised the alert.

| Flow | Run 1 (03:30) | Run 2 (03:36) | Action |
|---|---|---|---|
| 10.20.1.10 to 10.20.2.10, port 8080 | 27 | 3 | ACCEPT |
| 10.20.1.10 to 10.20.2.10, port 502 | 14 | 2 | REJECT |
| 10.20.1.10 to 10.20.2.10, port 502 | 14 | 1 | ACCEPT |

Detection: **ALERT** in both runs, for 14 and 2 rejected connections to Modbus port 502.

Port 502 appears as both ACCEPT and REJECT because Flow Logs record each network interface separately. The client's security group allowed the traffic out, and the server's security group rejected it, so the connection never completed.

Evidence: screenshot `docs/screenshots/07-aws-flowlogs-run1.png` (run 1) and `docs/evidence/07-aws-flowlogs.txt` (run 2)

## Cost control

| Step | Done |
|---|---|
| Free plan with credits, no paid upgrade | Yes |
| Zero spend budget alert | Set in the console |
| No NAT Gateway, no public IPs | Yes |
| Stack deleted after the test | Yes, 0 instances and 0 VPCs left |

Time running: 03:26-03:32 and 03:35-03:37 MST (about 8 minutes). Times: `docs/evidence/07-aws-times.txt`

## Lessons

- Run 1's detection output was saved only as a screenshot, and run 2 overwrote the text file. Fix: save each run to its own file before deleting the stack.
- Flow Logs show both ends of a connection. An ACCEPT on one interface and a REJECT on the other is normal when only one security group blocks.

## Limits

- One short run, small traffic. No long baseline.
- Flow Logs show addresses, ports, and accept or reject. They do not show Modbus content the way Zeek does.
