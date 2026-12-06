# proj-patroni-ha-postgres — Self-Managed HA PostgreSQL Cluster (Patroni + etcd + HAProxy) Behind the Web App

| Item | Details |
|------|---------|
| Level | Advanced |
| Estimated time | 5–7 days |
| Main Terraform resources | `aws_vpc` / subnets (reuse from `proj-web-app-elb-2nodes`), `aws_security_group`, `aws_instance` (etcd ×3, postgres ×3, haproxy ×2), `aws_ebs_volume` + `aws_volume_attachment` (PG data), `aws_placement_group`, `aws_lb` (NLB in front of HAProxy, optional), `aws_route53_record`, `aws_route53_zone` (private, `internal.ajaydwivedi.in`), `aws_iam_role` + profile, `aws_ssm_parameter` |
| Configuration tooling | cloud-init (`user_data`) for bootstrapping; **Ansible is the usual choice** for Patroni/etcd/HAProxy config, and Terraform provisions the servers. This project lets you choose — see §6. |
| AWS services | EC2, EBS, VPC, NLB/ALB (optional), Route 53 (public + private zones), IAM, SSM, CloudWatch |
| Estimated cost | 8 × `t3.medium`/`t3.small` + EBS + NLB ≈ $5–8/day. **Destroy each day when you stop.** |

---

## 1. Why this project exists

Managed databases (RDS/Aurora) hide the hard parts of high availability. Many organizations still run **self-managed PostgreSQL HA** on VMs, especially where they need full control, specific extensions, on-prem parity, or cost control. The standard open-source stack is:

| Component | Role |
|-----------|------|
| **PostgreSQL** | The database |
| **Patroni** | Agent on each DB node; manages PostgreSQL, performs leader election and automatic failover |
| **etcd** | Distributed key-value store (3 nodes); Patroni stores cluster state and the "leader lock" here |
| **HAProxy** | Routes client connections to whichever node is currently the **primary** (`/primary` health check via Patroni REST API on port 8008) |
| **Route 53 (private zone)** | Gives the app a stable DNS name, e.g. `pg-primary.internal.ajaydwivedi.in` → HAProxy |

Your job with Terraform is to build the **infrastructure** and the **wiring**. Patroni/etcd/HAProxy configuration is usually done by Ansible or templated cloud-init in organizations.

---

## 2. Prerequisites

- Completed `proj-web-app-elb-2nodes/` (VPC, subnets, SGs, IAM pattern, app nodes).
- Completed `proj-route53-domain-setup/` (you can create records; you know alias vs CNAME).
- Comfortable with Linux: `systemd`, `journalctl`, `ss -ltnp`, `sudo -u postgres psql`.
- Basic YAML for Patroni config.

---

## 3. Target architecture

```
                      ┌────────────── App tier (proj-web-app-elb-2nodes) ───────────────┐
                      │  app-node-1 ── app-node-2                                       │
                      └───────────────────────────┬─────────────────────────────────────┘
                                                  │  postgres://pg-primary.internal.ajaydwivedi.in:5432
                      ┌───────────────────────────▼──────────────────────────────────────┐
                      │ Private hosted zone: internal.ajaydwivedi.in                      │
                      │   pg-primary  → HAProxy VIP/NLB                                   │
                      │   pg-replica  → HAProxy VIP/NLB (port 5433, read-only)            │
                      └───────────────────────────┬──────────────────────────────────────┘
                                                  │
     ┌────────────────────────────────────────────┼─────────────────────────────────────┐
     │  DB tier — private subnets, 3 AZs                                                  │
     │                                                                                    │
     │  haproxy-1 (AZ-a)   haproxy-2 (AZ-b)          ← keepalived VIP (optional) or NLB  │
     │                                                                                    │
     │  pg-1 (AZ-a) ─┐                                                                    │
     │  pg-2 (AZ-b) ─┼─ Patroni cluster "pg-lab"    ← leader + sync/async standbys       │
     │  pg-3 (AZ-c) ─┘                                                                    │
     │                                                                                    │
     │  etcd-1 (AZ-a)  etcd-2 (AZ-b)  etcd-3 (AZ-c)  ← DCS (quorum = 2 of 3)             │
     └────────────────────────────────────────────────────────────────────────────────────┘
  Each pg node: EBS data volume (gp3, 20 GiB) mounted at /var/lib/postgresql
```

**Ports to know:**

| Port | Service | Used by |
|------|---------|---------|
| 5432 | PostgreSQL | app → HAProxy → pg; pg ↔ pg replication |
| 5433 | HAProxy read-only listener (replicas) | app read traffic |
| 8008 | Patroni REST API | HAProxy health checks |
| 2379 | etcd client | Patroni → etcd |
| 2380 | etcd peer | etcd ↔ etcd |
| 7000 | HAProxy stats (optional) | you, for observation |

---

## 4. Tasks

### Phase 1 — FOUNDATION (network, IAM, base instances)

1. **Reuse or extend the VPC** from `proj-web-app-elb-2nodes`. Add three **private DB subnets** in 3 AZs (etcd and PG need 3 AZs for quorum-friendly placement). Create one `db-*` subnet per AZ.
2. **Security groups** (one per role — name them by role, not by machine):

   | SG | Inbound |
   |----|---------|
   | `sg-etcd` | 2379, 2380 from `sg-etcd` and `sg-pg` |
   | `sg-pg` | 5432, 8008 from `sg-pg`, `sg-haproxy`, `sg-app` (8008 from haproxy only) |
   | `sg-haproxy` | 5432, 5433 from `sg-app`; 7000 from your IP |
   > Hint: you will need **self-referencing** rules (source = the SG itself). Use `aws_vpc_security_group_ingress_rule` with `referenced_security_group_id`.
   > Hint: Patroni and PostgreSQL replication both use `sg-pg` → `sg-pg` on 5432.
3. **IAM role** for all DB nodes: `AmazonSSMManagedInstanceCore`, and a policy allowing `ec2:DescribeInstances` and `ec2:DescribeTags` (used by Patroni's AWS-aware bootstrap, optional).
4. **Placement groups:** create a `spread` placement group for the etcd nodes, so they never share hardware.
5. **Instances:**
   - 3 × etcd (`t3.small`), one per AZ
   - 3 × PostgreSQL (`t3.medium`), one per AZ
   - 2 × HAProxy (`t3.small`), in 2 AZs
   - Use `for_each` over a map like:
     ```hcl
     variable "nodes" {
       type = map(object({ role = string, az = string, instance_type = string }))
     }
     ```
   - AMI from a data source (Ubuntu 24.04 LTS or Amazon Linux 2023 — pick one and stick with it).
6. **Data volumes:** for each PG node create an `aws_ebs_volume` (gp3, 20 GiB, **same AZ as the instance**) and attach with `aws_volume_attachment`. Hint: mismatched AZ is the #1 error here.

**Verify:** `aws ec2 describe-instances` shows 8 running instances across 3 AZs.

### Phase 2 — etcd CLUSTER (DCS)

Terraform provisions the servers; configuration is done through `user_data` or Ansible.

1. Install etcd on each etcd node (version 3.5+).
2. Write the etcd cluster configuration: `initial-cluster`, `initial-cluster-state = new`, `name`, `listen-client-urls`, `advertise-client-urls`, `listen-peer-urls`, `initial-advertise-peer-urls`.
   > Hint: `initial-cluster` is a comma-separated list `etcd-1=http://<private-ip>:2380,etcd-2=...`. Terraform knows all private IPs — use `templatefile()` to build this from `aws_instance.etcd[*].private_ip`.
   > Hint: Terraform can't pass the IPs to `user_data` of the same resource that creates them (circular). Solve with a **two-step apply**, a **static private IP** (`private_ip` argument, computed from `cidrhost`), or Ansible inventory generated from Terraform outputs. Document the choice.
3. Start etcd via systemd. Check quorum: `etcdctl endpoint health --cluster` and `etcdctl member list`.

**Verify:** `etcdctl endpoint health` reports healthy on all three nodes. Kill one etcd node — the cluster stays healthy (quorum 2/3). Kill two — it does not. Explain why.

### Phase 3 — PATRONI CLUSTER (PostgreSQL)

1. On each PG node install PostgreSQL 16, Patroni, and `python3-etcd` (or use `patroni[etcd3]`).
2. Write `/etc/patroni/patroni.yml` (template it with Terraform `templatefile()`). Key sections:
   - `scope: pg-lab` (cluster name — same on all 3 nodes)
   - `name:` (unique per node, e.g. `pg-1`)
   - `restapi:` listen on `0.0.0.0:8008`, `connect_address: <node-private-ip>:8008`
   - `etcd3:` `hosts:` list of the three etcd nodes
   - `bootstrap:` `dcs:` (ttl, loop_wait, retry_timeouts, `postgresql.parameters`, `use_pg_rewind: true`)
   - `postgresql:` `data_dir: /var/lib/postgresql/16/main` (on the EBS volume), `listen`, `connect_address`, `authentication:` (replication and superuser users and passwords from Secrets Manager — never in plain text in Git)
   > Use the Patroni documentation's sample `patroni.yml` as a reference — read it, don't copy blindly.
3. Start Patroni on all 3 nodes: `systemctl enable --now patroni`.
4. Check status: `patronictl -c /etc/patroni/patroni.yml list`. You should see one **Leader** and two **Replica** (or **Sync Standby**).

**Verify:**
```bash
patronictl -c /etc/patroni/patroni.yml list
psql -h pg-1 -U postgres -c "select pg_is_in_recovery();"   # false on leader, true on replicas
```

### Phase 4 — HAPROXY (single entry point)

1. Install HAProxy on the two HAProxy nodes.
2. Configure two frontends and two backends:
   - `frontend pg_primary` on `:5432` → `backend pg_primary` with the three PG nodes, health-checked with `option httpchk GET /primary` on port `8008`. Only the current leader returns 200.
   - `frontend pg_replica` on `:5433` → `backend pg_replica` with `option httpchk GET /replica` (returns 200 on healthy replicas).
   > Hint: HAProxy `server` lines use `check port 8008`. Look at the Patroni docs for the `/primary` and `/replica` endpoints.
3. Enable the HAProxy stats page on `:7000` (restricted by SG).
4. Optional: put the two HAProxy nodes behind an **NLB** (`aws_lb` with `load_balancer_type = "network"`, TCP listeners on 5432/5433) so the app has one stable endpoint.

**Verify:** connecting to HAProxy on 5432 from the app tier reaches the leader. Connect to 5433 to see a replica (`select pg_is_in_recovery();` returns `t`).

### Phase 5 — DNS (Route 53 private zone)

1. Create a **private hosted zone** `internal.ajaydwivedi.in` associated with your VPC (`aws_route53_zone` with `vpc { vpc_id = ... }`).
2. Create records:
   - `pg-primary.internal.ajaydwivedi.in` → A/alias to the NLB (or HAProxy IP, if no NLB)
   - `pg-replica.internal.ajaydwivedi.in` → A/alias to the NLB or HAProxy, port 5433 (note: DNS does not carry ports — the app must use the port explicitly)
   - `etcd-1.internal.ajaydwivedi.in` … `etcd-3` → private IPs (A records) — optional but helpful for humans
3. Test from an instance inside the VPC: `dig +short pg-primary.internal.ajaydwivedi.in`. From outside the VPC it should not resolve — this proves it is private.

> Learn this: the difference between a **public** zone (`ajaydwivedi.in`) and a **private** zone (`internal.ajaydwivedi.in`). Same tool, different audience.

### Phase 6 — CONNECT THE WEB APP

1. From the app nodes in `proj-web-app-elb-2nodes/`, change the database host from the old RDS/Aurora endpoint to `pg-primary.internal.ajaydwivedi.in`.
2. Store the DB credentials in Secrets Manager (reuse the pattern from earlier projects).
3. Run the app. Confirm reads/writes work.

### Phase 7 — FAILOVER DRILLS (the real learning)

Run each drill, measure, and write the result in `NOTES.md`:

1. **Planned switchover:** `patronictl switchover pg-lab` — move leader to another node. Measure time for the app to reconnect (run a loop with `psql` and timestamps).
2. **Unplanned failover:** stop Patroni or EC2 instance of the leader (`sudo systemctl stop patroni` or stop the instance). Watch `patronictl list` and the app's error window.
3. **etcd failure:** stop one etcd node — cluster keeps working. Stop a second — Patroni should demote the primary to protect data. Explain the behavior.
4. **Replica failure:** terminate one replica instance. Watch Terraform state drift and how to recreate it (`terraform apply` replaces it — but the replica must rejoin Patroni, which means your cloud-init must be idempotent).
5. **HAProxy failure:** stop HAProxy on one node; traffic continues on the other only if the NLB/VIP is configured for it.

### Phase 8 — OPERATE and DECOMMISSION

**Operate:**
- Add a **CloudWatch agent** or `node_exporter` + `postgres_exporter` (optional) and one alarm for `pg_replication_lag`.
- Practice a **rolling minor upgrade**: upgrade one replica, restart it, then `patronictl switchover`, then upgrade the old leader. Document the order.

**Decommission (order matters):**
1. Remove `pg-primary` and `pg-replica` DNS records and the app's DB config so nothing writes to the cluster.
2. Take a **backup**: `pg_dumpall` or an EBS snapshot of the leader's data volume (`aws ec2 create-snapshot`).
3. `patronictl pause` (optional), then stop Patroni on each node (`systemctl stop patroni`) so no failover happens during teardown.
4. `terraform destroy` for the instances, volumes, NLB, zones.
5. Confirm all EBS snapshots you want to keep still exist, and that orphan volumes are gone.

---

## 5. Expected deliverables

- Terraform code split into `network.tf`, `security.tf`, `iam.tf`, `compute-etcd.tf`, `compute-pg.tf`, `compute-haproxy.tf`, `storage.tf`, `dns.tf`, `outputs.tf`.
- `config/` folder (Patroni, etcd, HAProxy templates) rendered via `templatefile()`.
- `NOTES.md` with:
  - Architecture diagram (your version)
  - Failover timing table (planned vs unplanned, app-visible downtime)
  - etcd quorum experiment results
  - Decision: static IPs vs two-step apply vs Ansible
  - Decommission order and snapshot IDs kept

---

## 6. Hints, placeholders, and choices

```hcl
variable "vpc_id"               { type = string }
variable "private_subnet_ids"   { type = list(string) }     # 3 DB subnets in 3 AZs
variable "pg_version"           { type = string, default = "16" }
variable "patroni_scope"        { type = string, default = "pg-lab" }
variable "private_zone_name"    { type = string, default = "internal.ajaydwivedi.in" }
variable "db_secret_arn"       { type = string }
variable "admin_cidr"           { type = string }            # your IP for HAProxy stats
```

**Configuration approach — pick one and justify in `NOTES.md`:**

| Option | Pros | Cons |
|--------|------|------|
| **A. Terraform + cloud-init only** | One tool, good for learning the wiring | Hard to re-run changes; fragile for upgrades |
| **B. Terraform + Ansible** (recommended, most common in orgs) | Idempotent config, clean upgrades | Two tools; need inventory generated from Terraform outputs |
| **C. Terraform + pre-built AMI (Packer)** | Fast, immutable servers | Extra tool to learn |

Terraform outputs an Ansible inventory:
```hcl
output "ansible_inventory" {
  value = {
    etcd     = aws_instance.etcd[*].private_ip
    postgres = aws_instance.pg[*].private_ip
    haproxy  = aws_instance.haproxy[*].private_ip
  }
}
```

**Access:** use SSM Session Manager (`aws ssm start-session --target <instance-id>`) instead of SSH. Enable it with the IAM role from Phase 1.

---

## 7. Common pitfalls

- **etcd cluster never forms** — `initial-cluster` lists wrong IPs or the peer port (2380) is blocked by `sg-etcd`.
- **Patroni "no leader"** — etcd unreachable from PG nodes, or the `scope` name differs between nodes.
- **Replicas stuck in `starting`** — `pg_hba.conf` does not allow replication from other PG nodes (`host replication replicator <cidr> scram-sha-256`).
- **HAProxy marks all PG nodes DOWN** — the `/primary` check hits port 5432 instead of 8008, or Patroni's `restapi` listens on `127.0.0.1`.
- **EBS volume in wrong AZ** — attaching fails; the volume must be in the instance's AZ.
- **Split brain worry** — never run `pg_ctl` or `systemctl start postgresql` by hand outside Patroni. Patroni owns PostgreSQL.
- **Passwords in Git** — rendered `patroni.yml` contains secrets. Keep rendered files out of the repo (`.gitignore`) and fetch secrets from Secrets Manager at boot.
- **Forgetting SG self-references** — etcd and PG nodes need to talk to their own role.

---

## 8. Stretch goals

- Add a **synchronous standby** (`synchronous_mode: true` in Patroni DCS config) and measure the write latency cost.
- Run **pgBackRest** or **WAL-G** to S3 for continuous backups; test a point-in-time restore into a new node.
- Replace the NLB with **keepalived + VIP** on the two HAProxy nodes; compare with the NLB approach.
- Write a **Terraform module** `modules/patroni-cluster/` taking `node_count`, `az_list`, and `instance_type` so the same code could create a 5-node cluster.
- Use **Terraform `moved` blocks** to rename a PG node without destroying it.

---

## 9. Learning checklist

- [ ] Explained the roles of Patroni, etcd, HAProxy, and why etcd has 3 nodes
- [ ] Built 3-AZ network with self-referencing security groups
- [ ] Provisioned etcd, PG, HAProxy instances with `for_each` and EBS data volumes
- [ ] Rendered Patroni, etcd, HAProxy config with `templatefile()` or Ansible
- [ ] Verified leader election with `patronictl list`
- [ ] Created a **private** Route 53 zone and records for the database endpoints
- [ ] Connected the web app to the primary via DNS
- [ ] Ran planned switchover, unplanned failover, and etcd quorum experiments
- [ ] Performed a rolling minor upgrade and a clean, ordered decommission
