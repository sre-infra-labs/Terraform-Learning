# proj-web-app-elb-2nodes — Full Web App Behind an ELB with 2 App Nodes

| Item | Details |
|------|---------|
| Level | Intermediate |
| Estimated time | 3–4 days |
| Main Terraform resources | `aws_vpc`, `aws_subnet` (public/private), `aws_internet_gateway`, `aws_nat_gateway`, `aws_route_table`, `aws_security_group`, `aws_instance` (or launch template + ASG), `aws_lb`, `aws_lb_target_group`, `aws_lb_listener`, `aws_lb_target_group_attachment`, `aws_acm_certificate`, `aws_route53_record`, `aws_iam_role` + instance profile |
| AWS services | VPC, EC2, Application Load Balancer (ELB v2), ACM, Route 53, IAM, (optional) RDS/Aurora from the earlier projects |
| Estimated cost | 2 × `t3.small` + ALB + NAT Gateway ≈ $1–2/day. **NAT Gateway is the biggest hidden cost — destroy the same day.** |

---

## 1. Why this project exists

The classic three-tier pattern is the foundation of most business web apps:

```
Users ──HTTPS──► Route 53 (app.ajaydwivedi.in) ──► ALB (public subnets)
                                                    │
                                          App nodes (private subnets) ×2
                                                    │
                                          Database (private subnets)
```

This project builds the **web and app tiers** end to end and gives you a database to connect to. You will provision everything with Terraform, deploy a small app to two nodes, and expose it at `https://app.ajaydwivedi.in`.

---

## 2. Prerequisites

- `proj-route53-domain-setup/` completed (you know how to create records and an ACM certificate).
- Familiarity with `aws-vpc-ec2-nginx/` in this repo is helpful.
- An SSH key pair or SSM Session Manager access (recommended: SSM, no open port 22).

---

## 3. Target architecture

```
 Internet
    │
 Route 53: app.ajaydwivedi.in  (alias → ALB)
    │
 ┌──┴─────────────────────── VPC 10.20.0.0/16 ──────────────────────────────┐
 │  Public subnets  (AZ-a, AZ-b):  ALB  ·  NAT Gateway (AZ-a)               │
 │  Private app subnets (AZ-a, AZ-b):  app-node-1 (AZ-a), app-node-2 (AZ-b) │
 │  Private DB subnets (AZ-a, AZ-b):  RDS/Aurora (from earlier projects)    │
 └──────────────────────────────────────────────────────────────────────────┘
 Listeners:  HTTP :80 → redirect to HTTPS
             HTTPS :443 (ACM cert for app.ajaydwivedi.in) → target group :8080
 Health check: GET /health  → 200 OK
```

---

## 4. Application to deploy

Write (or use any) simple app that:

- listens on port **8080**
- serves `GET /` with an HTML page showing the **instance hostname** (so you can see the load balancer alternating between nodes)
- serves `GET /health` returning HTTP 200
- connects to the database using the endpoint and credentials from Secrets Manager (phase 3)

Suggested stacks: Python Flask, Node.js Express, or Go. Keep it under 100 lines. The **app is not the point** — the infrastructure is.

---

## 5. Tasks

### Phase 1 — NETWORK (VPC)

1. Create a VPC with CIDR `10.20.0.0/16`.
2. Create **6 subnets** across 2 AZs:
   - 2 public (ALB, NAT)
   - 2 private app
   - 2 private DB
   > Hint: use `cidrsubnet(var.vpc_cidr, 8, n)` to generate subnet CIDRs instead of hard-coding them.
3. Create an Internet Gateway, one NAT Gateway (in a public subnet) with an Elastic IP, and route tables:
   - public RT: `0.0.0.0/0 → IGW`
   - private RT: `0.0.0.0/0 → NAT`
   - DB RT: no default route
4. Associate subnets with the right route tables (`aws_route_table_association` with `for_each`).

**Verify:** `aws ec2 describe-route-tables --filters Name=vpc-id,Values=<id>` shows what you expect.

### Phase 2 — SECURITY GROUPS (least privilege)

Create three security groups and reference them by ID (not CIDR) where possible:

| SG | Inbound | Source |
|----|---------|--------|
| `sg-alb` | 80, 443 | `0.0.0.0/0` |
| `sg-app` | 8080 | `sg-alb` |
| `sg-db`  | 5432 | `sg-app` |

> Hint: `aws_vpc_security_group_ingress_rule` (provider v5+) is the modern way to write rules — prefer it over inline `ingress` blocks. Learn why inline blocks cause problems when mixed.

### Phase 3 — APP NODES and IAM

1. Create an IAM role with trust policy for `ec2.amazonaws.com`, attach:
   - `AmazonSSMManagedInstanceCore` (so you can use SSM instead of SSH)
   - A **custom inline policy** allowing `secretsmanager:GetSecretValue` on **only** the DB secret ARN (hint: use the ARN output from the RDS/Aurora project, or a variable).
2. Create an `aws_iam_instance_profile` and attach it to the nodes.
3. Create a **launch template** (`aws_launch_template`) with:
   - AMI looked up with a **data source** (latest Amazon Linux 2023 — hint: `data "aws_ssm_parameter"` on the public SSM AMI parameter path).
   - `user_data` (cloud-init) that installs the app and starts it as a `systemd` service.
   - `metadata_options { http_tokens = "required" }` (IMDSv2).
4. Create **two** instances — pick one of these approaches and document it:
   - **Option A:** `aws_instance` with `count = 2` (simple, good for learning).
   - **Option B:** `aws_autoscaling_group` with `min = 2, max = 2, desired = 2` using the launch template (closer to real production).
   Start with A; switch to B in phase 6.

### Phase 4 — LOAD BALANCER and HTTPS

1. Create the ALB (`aws_lb`, `load_balancer_type = "application"`, in the public subnets, `sg-alb`).
2. Create a **target group** (`aws_lb_target_group`):
   - `port = 8080`, `protocol = "HTTP"`, `target_type = "instance"`
   - `health_check { path = "/health" matcher = "200" }`
   - `deregistration_delay` — set to `30` for a faster lab cycle.
3. Attach both app nodes to the target group (`aws_lb_target_group_attachment` with `for_each`).
4. Create listeners:
   - `:80` → redirect to HTTPS (`default_action { type = "redirect" ... }`)
   - `:443` → forward to target group, using the **ACM certificate for `app.ajaydwivedi.in`** from the Route 53 project.
5. Create an alias record `app.ajaydwivedi.in` → ALB DNS name (`aws_route53_record` with `alias { ... evaluate_target_health = true }`). Use the ALB's `zone_id` for the alias target — **not** your hosted zone ID.

**Verify:**
```bash
curl -I http://app.ajaydwivedi.in        # 301 to https
curl https://app.ajaydwivedi.in          # shows hostname of node 1 or 2
for i in {1..6}; do curl -s https://app.ajaydwivedi.in | grep -o 'host:[^<]*'; done
```
You should see both nodes answering.

### Phase 5 — CONNECT THE DATABASE

1. Use the Secrets Manager secret from `proj-rds-postgres-lifecycle/` or `proj-aurora-postgres-cluster/`.
2. Pass the **DB endpoint** into the app via `user_data` templating (`templatefile()` — hint: pass `db_host`, `secret_arn`, `region` as template variables).
3. Confirm each node can connect: `psql` from the node via SSM Session Manager.
4. Add a `/db-check` route to the app that runs `SELECT 1` and returns the result (optional but valuable).

> Note: the DB security group must allow `5432` **from `sg-app` only**. Verify this with the AWS console "Reachability Analyzer" if you can.

### Phase 6 — OPERATE (change and recover)

Practice the changes organizations make to a live service:

1. **Scale out:** change `count` to 3 (or ASG `desired = 3`), apply, confirm the ALB registers the third node.
2. **Rolling change:** change the `user_data` (e.g. new app version string). Observe that Terraform replaces instances — and think about how to make it zero-downtime (`create_before_destroy`, or ASG instance refresh).
3. **Failure test:** stop the app on one node via SSM. Watch the ALB mark it unhealthy and route to the other node. Restore it.
4. **Switch to ASG (Option B):** migrate from `aws_instance` to `aws_autoscaling_group` + `aws_autoscaling_attachment`. Use `terraform state rm` **or** `moved {}` blocks — document which you used and why.
5. Add a CloudWatch alarm on `UnHealthyHostCount > 0` for the target group.

### Phase 7 — DECOMMISSION

1. Remove the `app.ajaydwivedi.in` record first (users stop reaching the ALB).
2. `terraform destroy` in this order (Terraform handles dependencies, but check the plan): listeners → target group attachments → ALB → target group → instances → NAT → EIP → subnets → VPC.
3. Confirm no leftover ENIs or NAT Gateway in the console (they are billed).

---

## 6. Expected deliverables

- Terraform code split into files: `network.tf`, `security.tf`, `iam.tf`, `compute.tf`, `lb.tf`, `dns.tf`, `outputs.tf`.
- `app/` folder with the app source and `user_data.sh.tpl`.
- `NOTES.md` covering:
  - Subnet CIDR plan and why
  - Security group reference chain (ALB → app → DB)
  - Health check behavior observed during the failure test
  - Option A vs Option B decision and `moved`/`state rm` used
  - Destroy order and anything Terraform did not clean up

---

## 7. Hints and placeholders

```hcl
variable "vpc_cidr"       { type = string, default = "10.20.0.0/16" }
variable "domain_name"    { type = string, default = "ajaydwivedi.in" }
variable "app_subdomain"  { type = string, default = "app" }
variable "app_port"       { type = number, default = 8080 }
variable "instance_type"  { type = string, default = "t3.small" }
variable "app_count"      { type = number, default = 2 }
variable "db_secret_arn"  { type = string }
```

Useful outputs: `alb_dns_name`, `app_url`, `instance_private_ips`, `target_group_arn`.

---

## 8. Common pitfalls

- Target group health check path returns 404 or 302 → the ALB marks nodes unhealthy. Make `/health` return exactly 200.
- App nodes in private subnets with no NAT → `user_data` cannot download packages and fails silently. Check `/var/log/cloud-init-output.log`.
- ACM certificate in the wrong region (must match the ALB's region).
- Alias record pointing to the ALB but using your hosted zone ID by mistake.
- Using inline `ingress` blocks and `aws_security_group_rule` together → Terraform fights itself.
- Forgetting to destroy the NAT Gateway and EIP.

---

## 9. Stretch goals

- Add an **HTTPS-only** policy and TLS 1.3 security policy on the listener (`ssl_policy`).
- Add **access logs** for the ALB to an S3 bucket (requires bucket policy for the regional ELB principal).
- Add **WAF** (`aws_wafv2_web_acl_association`) with the AWS managed common rule set.
- Put a **Route 53 weighted record** in front of two ALBs (blue/green between app versions).
- Move the code into a **module** `modules/web-tier/` and call it from `dev/` and `prod/` folders.

---

## 10. Learning checklist

- [ ] Designed a 2-AZ VPC with public, app, and DB subnets
- [ ] Used security group references instead of CIDRs
- [ ] Created launch template with IMDSv2 and a data-source AMI
- [ ] Built ALB, target group, listeners, and HTTP→HTTPS redirect
- [ ] Pointed `app.ajaydwivedi.in` to the ALB with an alias record
- [ ] Connected app nodes to the database via Secrets Manager
- [ ] Performed scale-out, rolling change, and failure test
- [ ] Destroyed everything in the correct order with no leftover billed resources
