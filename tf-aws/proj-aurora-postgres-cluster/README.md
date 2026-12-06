# proj-aurora-postgres-cluster — Aurora PostgreSQL: Create, Configure, Upgrade, Decommission

| Item | Details |
|------|---------|
| Level | Intermediate |
| Estimated time | 2–3 days |
| Main Terraform resources | `aws_rds_cluster`, `aws_rds_cluster_instance`, `aws_rds_cluster_parameter_group`, `aws_db_parameter_group`, `aws_db_subnet_group`, `aws_security_group`, `aws_kms_key`, `aws_secretsmanager_secret`, `aws_route53_record`, `aws_cloudwatch_metric_alarm` |
| AWS services | Aurora PostgreSQL, VPC, KMS, Secrets Manager, Route 53, CloudWatch |
| Estimated cost | 2 × `db.t4g.medium` instances (~$0.15/hour total) + storage. **Destroy the same day.** |

---

## 1. Why this project exists

Aurora is AWS's cloud-native, distributed PostgreSQL-compatible engine. Unlike RDS (one instance + optional standby), Aurora separates **compute** (DB instances) from **storage** (a shared cluster volume replicated across 3 AZs). In organizations you will see it for:

- Multi-AZ read scaling (reader endpoint)
- Fast failover (typically < 30 s)
- Global Database / cross-region replicas
- Serverless v2 workloads

Terraform models Aurora as **one cluster resource + N instance resources**. Most mistakes come from confusing these two levels. This project makes you handle both.

---

## 2. Prerequisites

- Finish `proj-rds-postgres-lifecycle/` first (concepts overlap heavily).
- `proj-route53-domain-setup/` completed, so the zone `ajaydwivedi.in` is under Terraform control (or you can read it with a data source).
- A VPC with at least 2 private subnets in different AZs.

---

## 3. Target architecture

```
                   Route 53 (ajaydwivedi.in)
   aurora-writer.ajaydwivedi.in  ──► CNAME ──► cluster writer endpoint
   aurora-reader.ajaydwivedi.in  ──► CNAME ──► cluster reader endpoint
                         │
          Aurora Cluster "lab-aurora-pg"  (engine: aurora-postgresql, 16.x)
          ├── Writer instance  "lab-aurora-pg-1"   db.t4g.medium
          └── Reader instance  "lab-aurora-pg-2"   db.t4g.medium  (different AZ)
          Storage: shared, auto-scaling, encrypted with KMS CMK
          Cluster parameter group: custom (shared settings)
          DB parameter group: custom (instance-level settings)
```

---

## 4. Tasks

### Phase 1 — CREATE

1. Create a **KMS customer-managed key** (`aws_kms_key` + `aws_kms_alias`) for Aurora encryption. Enable key rotation.
2. Create `aws_db_subnet_group` using two private subnets.
3. Create a security group allowing `5432` only from your app/bastion security group (for now, from your VPC CIDR).
4. Create `aws_rds_cluster`:
   - `engine = "aurora-postgresql"`, `engine_version = var.engine_version`
   - `database_name`, `master_username`
   - `manage_master_user_password = true` (AWS stores the password in Secrets Manager for you) **or** your own `random_password` approach — pick one and document why.
   - `kms_key_id`, `storage_encrypted = true`
   - `backup_retention_period = 7`
   - `preferred_backup_window`, `preferred_maintenance_window`
   - `skip_final_snapshot = true` **for now** (we change this in Phase 4).
5. Create **two** `aws_rds_cluster_instance` resources using `count` (or `for_each`):
   - Instance 1 = writer (first instance is the writer by default)
   - Instance 2 = reader
   - Hint: `availability_zone` or leave AWS to place them. Use `promotion_tier` to control failover order.
6. Apply, then verify endpoints:
   ```bash
   aws rds describe-db-clusters --db-cluster-identifier lab-aurora-pg \
     --query 'DBClusters[0].[Endpoint,ReaderEndpoint,Status]'
   ```

**Verify:** `psql` to the writer endpoint works; `INSERT` on writer, `SELECT` on reader endpoint returns the row.

### Phase 2 — CONFIGURE

1. Create a **cluster parameter group** (`aws_rds_cluster_parameter_group`, family `aurora-postgresql16`) with:
   - `rds.force_ssl = 1`
   - `log_min_duration_statement = 500`
   - `shared_preload_libraries` (add `pg_stat_statements` — requires reboot; use `apply_method = "pending-reboot"`)
2. Create a **DB parameter group** (`aws_db_parameter_group`, family `aurora-postgresql16`) with instance-level settings (e.g. `log_connections = 1`).
3. Attach both to the cluster and instances. Apply and note which changes need a reboot.
4. Add **Route 53 records** in `ajaydwivedi.in`:
   - `aurora-writer.ajaydwivedi.in` → CNAME to the cluster writer endpoint
   - `aurora-reader.ajaydwivedi.in` → CNAME to the reader endpoint
   > Hint: cluster endpoints end in `.rds.amazonaws.com`; use that full hostname as the CNAME target.
   > Learn: CNAME vs alias — this target is not an AWS-managed alias target, so CNAME is correct here.
5. Enable **Enhanced Monitoring** and **Performance Insights** on the instances.
6. Create a CloudWatch alarm on `CPUUtilization` > 80% for 5 minutes (`aws_cloudwatch_metric_alarm`). Use an SNS topic (optional) for notification.

**Verify:** connect via `aurora-writer.ajaydwivedi.in` with `sslmode=require`. Run `SHOW rds.force_ssl;`.

### Phase 3 — UPGRADE

Aurora has two upgrade paths to practice:

**3a. Minor version (e.g. 16.4 → 16.6)**
- Change `engine_version` on the cluster. Set `allow_major_version_upgrade = false`.
- Let Aurora upgrade the **reader first**, then the writer (this is the recommended order; observe the sequence in the console events).
- Use `apply_immediately = false` and the maintenance window.
- Record the **cluster events** (`aws rds describe-events --source-type db-cluster --duration 120`) in `NOTES.md`.

**3b. Major version (16 → 17)**
- Create a **new cluster parameter group** for `aurora-postgresql17` (families do not carry over).
- Change `engine_version`, set `allow_major_version_upgrade = true`.
- Compare with the **snapshot-restore blue/green** approach: create `lab-aurora-pg-v17` from a snapshot, upgrade it, test, then move the Route 53 CNAME `aurora-writer.ajaydwivedi.in` to the new cluster endpoint. Measure the time the DNS change takes with `dig` (watch the TTL you set).
- Alternatively, use **RDS Blue/Green Deployments** (`aws_rds_blue_green_deployment` may not be available in every provider version — check the provider docs first; if unavailable, do it manually in the console and document it).

Record: downtime, number of connection errors seen by a test loop like
```bash
while true; do psql "$CONN" -Atc "select now()" || echo FAIL; sleep 1; done
```

### Phase 4 — DECOMMISSION

1. Set `deletion_protection = true` on the cluster and apply. Confirm `terraform destroy` fails.
2. Set `deletion_protection = false`, then `skip_final_snapshot = false` and `final_snapshot_identifier` set.
3. Remove Route 53 `aurora-writer` and `aurora-reader` records **before** destroying the cluster (so no app keeps pointing to a missing endpoint). Note the order in `NOTES.md`.
4. `terraform destroy`, then verify:
   - Final cluster snapshot exists
   - No cluster instances remain
   - KMS key is **scheduled for deletion** (`deletion_window_in_days = 7`) — KMS keys cannot be deleted instantly.
5. Delete or let expire any Secrets Manager secret that was created.

---

## 5. Expected deliverables

- Terraform code (no secrets committed).
- `NOTES.md` with:
  - Cluster endpoints and DNS records you created
  - Reboot-required parameters and why
  - Minor and major upgrade timelines and events
  - Blue/green or in-place decision and reason
  - Decommission order and final snapshot name
- Output of `dig +short aurora-writer.ajaydwivedi.in` before and after the major-upgrade switch.

---

## 6. Hints and placeholders

```hcl
variable "engine_version"   { type = string }   # e.g. "16.6" — list with: aws rds describe-db-engine-versions --engine aurora-postgresql
variable "instance_class"   { type = string, default = "db.t4g.medium" }
variable "instance_count"   { type = number, default = 2 }
variable "zone_name"        { type = string, default = "ajaydwivedi.in" }
```

- Cluster-level vs instance-level arguments: `engine`, `engine_version`, `kms_key_id`, `backup_retention_period` belong to the **cluster**. `instance_class`, `publicly_accessible`, `db_parameter_group_name`, `promotion_tier` belong to the **instance**.
- `depends_on` is needed when a record references the cluster endpoint and you remove the cluster later.
- Use `terraform state show aws_rds_cluster.this` to see the real endpoints after apply.

---

## 7. Common pitfalls

- Creating `aws_rds_cluster_instance` before the cluster is ready (add references, not manual waits).
- Using an instance-class not supported by Aurora (`db.t3.micro` is not supported for Aurora PostgreSQL).
- Forgetting that the cluster `skip_final_snapshot = true` means you **lose data** on destroy.
- KMS key deletion is delayed — `terraform destroy` will finish but the key lingers in "pending deletion".
- DNS caching: a CNAME change does not take effect instantly on clients that cached the old record.

---

## 8. Cleanup

Phase 4 covers destruction. Also delete the `lab-aurora-pg-v17` cluster and its snapshots if still present.

---

## 9. Stretch goals

- Switch the reader to **Aurora Serverless v2** (`serverlessv2_scaling_configuration` on the cluster, instance class `db.serverless`) and compare cost and scaling behavior.
- Create a **cross-region read replica** (second provider alias for another region) — this is the start of an Aurora Global Database setup.
- Turn on **IAM database authentication** (`iam_database_authentication_enabled = true`) and connect with a token from `aws rds generate-db-auth-token`.
- Write a `terraform test` (`.tftest.hcl`) that checks the cluster has `storage_encrypted = true`.

---

## 10. Learning checklist

- [ ] Explained cluster vs instance resources in Terraform
- [ ] Used KMS CMK for encryption
- [ ] Created writer/reader endpoints and Route 53 CNAMEs
- [ ] Applied cluster and DB parameter groups
- [ ] Performed minor and major upgrades with observed events
- [ ] Decommissioned with snapshot, DNS cleanup first, KMS scheduled deletion
