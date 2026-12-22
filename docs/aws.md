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

## Results (2026-12-22, 03:36 MST)

| Flow | Count | Action |
|---|---|---|
| 10.20.1.10 to 10.20.2.10:8080 | 3 | ACCEPT |
| 10.20.1.10 to 10.20.2.10:502 | 2 | REJECT |
| 10.20.1.10 to 10.20.2.10:502 | 1 | ACCEPT |

Detection: **ALERT**, 2 rejected connections to Modbus port 502.

The single 502 ACCEPT is recorded on the client's network interface, whose security group allows outbound traffic. The server's security group rejected it, so the connection never completed.

Evidence: `docs/evidence/07-aws-flowlogs.txt`

## Cost control

| Step | Done |
|---|---|
| Free plan with credits, no paid upgrade | Yes |
| Zero spend budget alert | Set in the console |
| No NAT Gateway, no public IPs | Yes |
| Stack deleted after the test | Yes, 0 instances and 0 VPCs left |

Time running: 03:26-03:32 and 03:35-03:37 MST (about 8 minutes). Times: `docs/evidence/07-aws-times.txt`

## Lessons

- The stack was deleted before the detection script ran on the first try, which lost the Flow Logs. Fix: run detection, save the output, then delete.
- Flow Logs show both sides of a connection. An ACCEPT on one interface and a REJECT on another is normal when only one security group blocks.

## Limits

- One short run, small traffic. No long baseline.
- Flow Logs show addresses, ports, and accept or reject. They do not show Modbus content the way Zeek does.
