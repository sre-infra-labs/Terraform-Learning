# proj-rds-postgres-lifecycle — Create, Configure, Upgrade, Decommission RDS PostgreSQL

| Item | Details |
|------|---------|
| Level | Beginner–Intermediate |
| Estimated time | 1–2 days (spread across 4 phases) |
| Main Terraform resources | `aws_db_subnet_group`, `aws_db_parameter_group`, `aws_db_option_group` (optional), `aws_security_group`, `aws_db_instance`, `aws_secretsmanager_secret`, `random_password`, `aws_db_snapshot` (data source) |
| AWS services | RDS for PostgreSQL, VPC (default VPC is acceptable for this project), Secrets Manager, CloudWatch |
| Estimated cost | `db.t4g.micro` (or `db.t3.micro` if t4g is not available) ≈ $0.02/hour + storage. **Destroy within the same day.** |

---

## 1. Why this project exists

Almost every organization runs managed PostgreSQL. In day-to-day work, a DevOps/platform engineer does **four things** to an RDS instance over its life:

1. **Create** it with the right network, security, and parameters.
2. **Configure** it (parameter groups, backups, maintenance windows, monitoring, encryption).
3. **Upgrade** it (minor version patching and major version upgrade) without losing data.
4. **Decommission** it safely (final snapshot, deletion protection, removing secrets).

This project walks you through those four phases, **each one as a separate Terraform change** against the same state. That is the skill being tested: changing infrastructure that already holds data.

---

## 2. Prerequisites

- Completed (or familiar with) `aws-vpc/` and `aws-networking/` in this repo.
- Terraform ≥ 1.6, `psql` client installed locally (`sudo apt install postgresql-client`).
- Know your default VPC ID and at least two subnets in different AZs (RDS subnet groups require 2 AZs).

---

## 3. Target architecture

```
  VPC (default or your own)
  ├── Subnet group: subnet-az-a, subnet-az-b
  ├── Security group "rds-pg-sg"  : inbound 5432 from YOUR_IP/32 only
  ├── Parameter group "pg16-custom": log_min_duration_statement, max_connections, shared_buffers
  └── RDS PostgreSQL instance "pg-lab-db"
        - engine_version: 16.x  (phase 3 upgrades to 17.x)
        - storage: gp3, 20 GiB, autoscaling to 50 GiB
        - backup_retention_period: 7 days
        - performance insights: on
        - password stored in Secrets Manager
```

---

## 4. Tasks

### Phase 1 — CREATE

1. Create a folder layout such as:
   ```
   proj-rds-postgres-lifecycle/
   ├── providers.tf
   ├── variables.tf
   ├── network.tf        # subnet group, security group
   ├── database.tf       # parameter group, db instance
   ├── secrets.tf        # password + Secrets Manager
   ├── outputs.tf
   └── terraform.tfvars  # DO NOT commit real values
   ```
2. Generate the master password with `random_password` (length 24, no `/ @ " '` characters).
3. Store the credentials in **AWS Secrets Manager** as a JSON object `{username, password, host, port, dbname}`.
   - Hint: `jsonencode({...})` in `aws_secretsmanager_secret_version`.
4. Create `aws_db_instance` with:
   - `engine = "postgres"`, `engine_version = var.pg_version` (start with `16.x`, check available versions with `aws rds describe-db-engine-versions --engine postgres --query 'DBEngineVersions[].EngineVersion'`).
   - `instance_class = var.instance_class`
   - `db_subnet_group_name`, `vpc_security_group_ids`
   - `publicly_accessible = false` (you will test from an EC2 bastion or via SSM later; for this lab you may temporarily set `true` and restrict SG to your IP).
   - `storage_encrypted = true`
5. Run `terraform apply`, then connect:
   ```bash
   psql "host=<ENDPOINT> port=5432 dbname=<DB> user=<USER> sslmode=require"
   ```
   Retrieve the password from Secrets Manager with `aws secretsmanager get-secret-value`, never from `.tfstate` by copy-paste.

**Verify:** `SELECT version();` returns the expected 16.x version.

### Phase 2 — CONFIGURE

1. Create a **custom parameter group** family `postgres16` and set:
   - `log_min_duration_statement = 500` (log queries slower than 500 ms)
   - `log_connections = 1`
   - `max_connections = 100`
   - `rds.force_ssl = 1`
   > Hint: parameters that need reboot use `apply_method = "pending-reboot"`.
2. Attach the parameter group to the instance and apply. Observe that some parameters need a reboot.
3. Change the backup configuration:
   - `backup_retention_period = 7`
   - `backup_window = "03:00-04:00"`
   - `maintenance_window = "sun:04:00-sun:05:00"`
   - `copy_tags_to_snapshot = true`
4. Enable **Performance Insights** and **enhanced monitoring** (`monitoring_interval = 60`, requires an IAM role — hint: `aws_iam_role` with trust principal `monitoring.rds.amazonaws.com` and the managed policy `AmazonRDSEnhancedMonitoringRole`).
5. Enable **CloudWatch log exports** for `postgresql`.

**Verify:** `terraform plan` after apply shows **no changes**. Note which changes triggered a reboot.

### Phase 3 — UPGRADE

Two kinds of upgrades — do both:

**3a. Minor version upgrade (e.g. 16.3 → 16.4)**
- Change `engine_version` and set `auto_minor_version_upgrade = false` so you control timing.
- Set `apply_immediately = false` so the upgrade happens in the maintenance window.
- Before applying: take a **manual snapshot** (`aws_db_snapshot` resource, or console/CLI) and record the snapshot name in `NOTES.md`.

**3b. Major version upgrade (16 → 17)**
- Change `engine_version` to `17.x` and set `allow_major_version_upgrade = true`.
- Create a **new parameter group** for family `postgres17` (parameter groups are family-specific — this is a common trap).
- Run `terraform plan` and read it carefully. Expect a **replacement or in-place upgrade**; in-place major upgrade is how RDS does it, but understand the downtime.
- Practice the safer alternative: restore a snapshot into a **new** instance `pg-lab-db-17` with Terraform (`snapshot_identifier`), upgrade that copy, test with `psql`, then switch your app's DNS (Route 53 CNAME from `proj-route53-domain-setup/`) — this is the blue/green style many organizations use.

Record in `NOTES.md`: downtime observed, plan output summary, and how long the upgrade took.

### Phase 4 — DECOMMISSION

This is where mistakes cost money or data. Do it in this order:

1. Turn **deletion protection** on: `deletion_protection = true`, apply.
2. Try `terraform destroy` — it should **fail**. Read the error.
3. Set `deletion_protection = false` and apply.
4. Set `skip_final_snapshot = false` and `final_snapshot_identifier = "pg-lab-final-${formatdate(...)}"`.
   > Hint: `final_snapshot_identifier` cannot contain uppercase letters or `__`-style patterns; test your name with `terraform console`.
5. Run `terraform destroy`. Confirm a final snapshot exists in the console.
6. Delete the Secrets Manager secret. Note: secrets have a **recovery window** (use `recovery_window_in_days = 7`, or `0` to force-delete immediately — discuss why organizations use the window).
7. Verify nothing remains: `aws rds describe-db-instances` and `aws secretsmanager list-secrets` show none of your resources.

---

## 5. Expected deliverables

- Terraform code in this folder, committed without secrets.
- `NOTES.md` containing:
  - Parameter group diff between phase 1 and phase 2
  - Snapshot names taken before each change
  - Upgrade downtime observations (3a and 3b)
  - Output of the final `terraform destroy`
- A screenshot or CLI output showing the final snapshot exists.

---

## 6. Hints and placeholders

```hcl
variable "pg_version"      { type = string }   # e.g. "16.4"
variable "instance_class"  { type = string }   # e.g. "db.t4g.micro"
variable "db_name"         { type = string, default = "appdb" }
variable "allowed_cidr"    { type = string }   # e.g. "x.x.x.x/32"  (your IP)
variable "environment"     { type = string, default = "lab" }
```

- Use `lifecycle { ignore_changes = [password] }` only when you rotate passwords outside Terraform — understand the trade-off first.
- Use `terraform state list` and `terraform state show aws_db_instance.this` to inspect what Terraform knows.
- Use `terraform plan -out=tfplan` then `terraform show tfplan` to review before applying — a habit used in every serious team.

---

## 7. Common pitfalls

- `DBSubnetGroupDoesNotCoverEnoughAZs` — you need subnets in at least 2 AZs.
- Parameter group family mismatch (`postgres16` vs `postgres17`).
- Forgetting `storage_encrypted` or `skip_final_snapshot` defaults.
- Major upgrade planned as in-place when your app is not tested against PG 17 — always test first.
- Leaving the instance running overnight.

---

## 8. Cleanup

Phase 4 is the cleanup. Also delete any `pg-lab-db-17` copy and its snapshots if they are not needed.

---

## 9. Stretch goals

- Move the password to **RDS-managed master user secret** (`manage_master_user_password = true`) and compare with your own Secrets Manager approach.
- Add a **CloudWatch alarm** on `FreeStorageSpace` and `CPUUtilization` (`aws_cloudwatch_metric_alarm`).
- Use a **`terraform` module** `modules/rds-postgres/` so the same code can create `dev`, `staging`, `prod` workspaces with different `tfvars`.
- Use **Terraform workspaces** or separate state files for `dev` and `prod`.

---

## 10. Learning checklist

- [ ] Created RDS with subnet group, SG, parameter group, encryption
- [ ] Stored credentials in Secrets Manager via Terraform
- [ ] Changed parameters and observed reboot-required behavior
- [ ] Performed minor upgrade with snapshot taken first
- [ ] Performed major upgrade through a restored copy (blue/green style)
- [ ] Decommissioned with deletion protection, final snapshot, and secret cleanup
