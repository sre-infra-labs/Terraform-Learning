# Setup Multi-Region PostgreSQL Cluster

Create 3 pg nodes in ap-south-1 region in different AZs (vpc cidr - 10.1.0.0/16)
Create 3 pg nodes in ap-south-2 region in different AZs (vpc cidr - 10.2.0.0/16)

setup connectivity between nodes of 2 regions using cross-region vpc peering.

within each vpc, we create 6 subnets (3 public, 3 private).

we will setup postgresql cluster of 3 pg nodes on each region.
ap-south-1 hosts primary cluster. ap-south-2 hosts dr cluster.
DR cluster is connected using cascading replication.

For this postgresql cluster setup tools  used are - postgresql 17, patroni, etcd, pgbackrest (backup to s3 bucket).

each node is connected to both private & public subnet. public subnet would be attached with internet gateway to allow internet from pg host.

I want to connect these pg hosts from my personal laptop. so we need public ips are well assigned to each host.

> **Update 1:** the DR region is optional. The primary cluster is deployed first. DR can be added
> later with `enable_dr = true` (Step 14), and removed again (Step 15).
>
> **Update 2:** DB nodes are **private only** (no public subnet attachment, no public IP). You reach
> them from your laptop with **SSM Session Manager** or **EC2 Instance Connect**. A **Node.js app tier**
> (2 nodes behind an **ALB**) sits in front of the DB. The app connects to the primary leader through
> an internal **NLB** that acts as the **VIP**. The app nodes have both a public ENI and a private ENI.

---

# Terraform implementation guide (floci)

This guide is a fill-in-the-blanks walkthrough. Every `.tf` file already has its resource
blocks, variables and outputs declared; `# TODO` lines tell you which arguments to write.
Work through the steps in order. Each step ends with a check you can run.

Target: everything runs against the **floci** local emulator (`http://localhost:4566`),
not real AWS.

The DB layout follows the Ansible project `PostgreSQL-Learning/playbook-install-pg-cluster-docker-etcd`
(`hosts.yml`):

| Cluster | Nodes | Roles | Notes |
|---|---|---|---|
| Primary (ap-south-1) | pg1, pg2, pg3 | leader-candidate, sync standby, `nosync` + `nofailover` replica | Always deployed, private only |
| App (ap-south-1) | app1, app2 | Node.js, behind an ALB | Always deployed |
| DR (ap-south-2) | pg4 (+ pg5, pg6 optional) | standby leader, optional replicas | Optional, see Step 14 |

## Traffic and access

```
 laptop ── http ──► ALB (public subnets)                       app1, app2 (public ENI + private ENI)
                       │                                          │               │
                       └──────────── port 3000 ───────────────────┘               │
                                                                                   │ port 5432 (DB VIP)
 laptop ── SSM / EIC ─► DB nodes pg1..pg3 (private, no public IP)                  ▼
                                                              internal NLB  (the VIP, private subnets)
                                                                      │ only the Patroni leader (GET /primary)
                                                                      ▼
                                                         pg1 / pg2 / pg3  (Patroni + etcd + PostgreSQL 18)
                                                                      │
                                       DR only (enable_dr): standby leader pg4 streams via the same NLB
```

## Design decisions (read first)

| # | Decision | Why |
|---|---|---|
| 1 | One root stack; DR switched by `enable_dr` (default `false`) | DR can be added or removed later with the same code. No second state file. |
| 2 | Primary, NLB, app tier: no `count`. DR network, DR cluster, peering: `count = enable_dr ? 1 : 0` | Turning DR on must only **add** resources. Step 14 checks this in the plan. |
| 3 | Primary pg_hba and security group already allow the **DR CIDR** from the start | Those values are known even when DR is off, so the primary does not change when DR is enabled. |
| 4 | The `standby_cluster_slot` is **not** created at primary bootstrap | A permanent physical slot with no consumer keeps WAL and fills the disk. It is created when DR is enabled (Step 14), with the `patronictl edit-config` the DR failover guide uses. |
| 5 | `user_data_replace_on_change = false` on DB and app nodes | user_data is a one-time bootstrap. Editing a template must not replace running nodes. |
| 6 | Each cluster has its own etcd | Same as the Ansible project: DCS per cluster; only the streaming link crosses regions. |
| 7 | **The DB VIP is an internal NLB** in the primary region. Health check = Patroni `GET /primary` on 8008 | This is the AWS equivalent of the `172.18.0.10` VIP. The app and the DR standby both use its DNS name. `primary_endpoint_host` is no longer an input. |
| 8 | DB nodes have **no public IP**. Outbound goes through a NAT gateway | Package install, pgbackrest and the SSM agent still need internet access. |
| 9 | Access to DB nodes is **SSM Session Manager** and **EC2 Instance Connect** (endpoint in the private subnet). No SSH from the internet | You asked for this. Nothing is exposed to the internet except the ALB. |
| 10 | App nodes have **two ENIs**: device 0 in a public subnet (ALB + internet), device 1 in a private subnet (DB) | You asked for this. The default route stays on device 0. |
| 11 | DB access from the app uses the **NLB DNS name** only | The app never needs to know which node is leader. Failover is handled by Patroni and the NLB health check. |

## Project layout

```
tf-multi-region-pg-cluster/
├── README.md                      <- this file
├── backend.tf                     STEP 1  remote state (floci S3)
├── providers.tf                   STEP 2  two providers: aws.primary (ap-south-1), aws.dr (ap-south-2)
├── variables.tf                   STEP 2  root inputs
├── terraform.tfvars.example       STEP 2  copy to terraform.tfvars
├── main.tf                        STEP 9  calls ONE module: pg_platform
├── outputs.tf                     STEP 9  re-exports from pg_platform
└── modules/
    ├── pg-platform/               STEP 8  wrapper: hides everything below from the root
    │   ├── main.tf                         always-on + count-gated (DR) module calls
    │   ├── variables.tf                    the only inputs a user of the module sees
    │   └── outputs.tf
    ├── region-network/            STEP 3  VPC, 3 public + 3 private subnets, IGW, NAT, EIC endpoint
    │   ├── main.tf
    │   ├── variables.tf
    │   └── outputs.tf
    ├── pgbackrest-s3/             STEP 5  backup bucket + node IAM role (pgbackrest + SSM)
    │   ├── main.tf
    │   ├── variables.tf
    │   └── outputs.tf
    ├── pg-cluster/                STEP 6  one DB cluster (primary OR standby): private nodes, SG, bootstrap
    │   ├── main.tf
    │   ├── variables.tf
    │   ├── outputs.tf
    │   └── templates/
    │       ├── bootstrap.sh.tpl           EC2 user_data (postgres, etcd, patroni, pgbackrest)
    │       ├── patroni.yml.tpl            patroni config (tags, pg_hba, optional standby_cluster)
    │       └── pgbackrest.conf.tpl        pgbackrest -> S3 config
    ├── pg-nlb/                    STEP 6b the DB VIP: internal NLB -> Patroni leader
    │   ├── main.tf
    │   ├── variables.tf
    │   └── outputs.tf
    ├── app-tier/                  STEP 7  ALB (public) + 2 Node.js nodes (public + private ENI)
    │   ├── main.tf
    │   ├── variables.tf
    │   ├── outputs.tf
    │   └── templates/
    │       ├── bootstrap.sh.tpl           EC2 user_data for the Node.js app
    │       └── app.env.tpl                DB connection settings for the app
    └── vpc-peering/               STEP 4  cross-region peering + routes both ways (only with DR)
        ├── main.tf
        ├── variables.tf
        └── outputs.tf
```

### Why modules?

- The **root** only knows `pg_platform` and its inputs (regions, CIDRs, AZs, node lists, app settings, `enable_dr`).
- `pg-platform` decides how backup, network, DB cluster, VIP, app tier, DR and peering fit together.
- `region-network`, `pg-cluster`, `pg-nlb` and `app-tier` are reused; the caller never sees subnet math,
  ENI wiring, NLB target groups or Patroni config.

## Step 0 - Prerequisites

1. Floci is running and healthy:
   ```bash
   curl -s http://localhost:4566/_floci/health
   docker ps --format '{{.Names}}\t{{.Status}}' | grep floci-aws
   ```
2. Use the floci test credentials for every command:
   ```bash
   export AWS_ACCESS_KEY_ID=test
   export AWS_SECRET_ACCESS_KEY=test
   export AWS_DEFAULT_REGION=ap-south-1
   export FLOCI=http://localhost:4566
   aws --endpoint-url $FLOCI sts get-caller-identity
   ```
3. Create the Terraform state bucket (use the same bucket as tf-ec2 if it already exists):
   ```bash
   aws --endpoint-url $FLOCI s3 ls
   aws --endpoint-url $FLOCI s3 mb s3://<STATE_BUCKET>     # only if missing
   ```
4. Terraform **>= 1.10** (needed for `use_lockfile`) and AWS provider `~> 6.0`.
5. For laptop access (Step 12): AWS CLI v2, the **Session Manager plugin**, and `psql`.
6. Optional, used in Step 14: `jq`.

**Lessons from tf-ec2 - copy these into every provider and backend block:**
- `skip_requesting_account_id = true` and `skip_metadata_api_check = true`. Without
  `skip_requesting_account_id` on the **backend**, Terraform calls real AWS STS with the fake key
  and fails with `InvalidClientTokenId` 403.
- Point **every** endpoint (including `sts` and `iam` in the backend) at floci. Replace the old
  `endpoint` / `dynamodb_endpoint` arguments with an `endpoints { }` block.

## Step 1 - Remote state (`backend.tf`)

Fill the `TODO` values, copying the auth/skip arguments from `tf-ec2/provider.tf`:

```hcl
terraform {
  backend "s3" {
    bucket = "<STATE_BUCKET>"
    key    = "tf-multi-region-pg-cluster/terraform.tfstate"
    region = "ap-south-1"
    # access_key, secret_key, skip_*, use_path_style, use_lockfile, encrypt  (from tf-ec2)
    endpoints = {
      s3  = "<FLOCI>"
      sts = "<FLOCI>"
      iam = "<FLOCI>"
    }
  }
}
```

**Check:** nothing to run yet - it is validated in Step 10.

## Step 2 - Providers, root variables and tfvars

### 2a. `providers.tf`
- `required_version = ">= 1.10.0"` and `aws` `~> 6.0`.
- Two `provider "aws"` blocks:
  - `alias = "primary"`, `region = var.primary_region`
  - `alias = "dr"`, `region = var.dr_region`
- Both: `access_key`/`secret_key` = `"test"`, the skip flags, `s3_use_path_style = true`, and an
  `endpoints { }` block listing every service you touch (`ec2`, `elbv2`, `iam`, `sts`, `s3`, `ssm`) -> `var.floci_endpoint`.
  Note: the ALB and NLB use the `elbv2` endpoint key.
- The DR provider is configured even when DR is off. It makes no API calls while `enable_dr = false`.

### 2b. `variables.tf`
Every variable is declared. Groups:
- Networking: `primary_vpc_cidr`, `dr_vpc_cidr`, `primary_azs`, `dr_azs`.
- DB: `primary_nodes`, `dr_nodes` (lists of `{ name, az, nofailover, nosync }`), `instance_type`, `cluster_name`, `pg_version`, `backup_bucket_name`.
- DR switch: `enable_dr` (default `false`).
- App: `app_nodes` (two entries), `app_instance_type`, `app_port`, `alb_allowed_cidr`, `db_name`, `db_user`.
- Secrets (sensitive): `db_superuser_password`, `replication_password`, `db_app_password`.

### 2c. `terraform.tfvars`
```bash
cp terraform.tfvars.example terraform.tfvars
# edit CHANGE_ME values: alb_allowed_cidr (your laptop IP /32), backup_bucket_name
# keep enable_dr = false for now
export TF_VAR_db_superuser_password='<choose>'
export TF_VAR_replication_password='<choose>'
export TF_VAR_db_app_password='<choose>'
```
Do **not** commit `terraform.tfvars` if it contains real values.

**Check:**
```bash
terraform fmt -recursive
```

## Step 3 - Region network (`modules/region-network/`)

Used for the primary VPC always, and for the DR VPC only when `enable_dr = true`.

### 3a. `main.tf`
Fill in, in this order:
1. `aws_vpc.this` - `cidr_block = var.vpc_cidr`, DNS support and hostnames on.
2. `aws_subnet.public` (count 3) - `cidr_block = cidrsubnet(var.vpc_cidr, 8, count.index)`,
   `availability_zone = var.azs[count.index]`, `map_public_ip_on_launch = false`.
3. `aws_subnet.private` (count 3) - `cidr_block = cidrsubnet(var.vpc_cidr, 8, count.index + 10)`.
4. `aws_internet_gateway.this`.
5. `aws_route_table.public` + `aws_route.public_default` (`0.0.0.0/0` -> IGW) + associations.
6. `aws_eip.nat` + `aws_nat_gateway.this` in **public subnet 0**, with `depends_on` the IGW.
7. `aws_route_table.private` + `aws_route.private_default` (`0.0.0.0/0` -> NAT) + associations.
   The peering module adds the peer VPC route to this same table later.
8. `aws_security_group.eic` and `aws_ec2_instance_connect_endpoint.this` in **private subnet 0**.
9. Optional: uncomment `aws_vpc_endpoint.s3` (gateway type) on the private route table, so pgbackrest
   uses S3 without NAT. Check floci supports it; skip if not.

**Important:** `azs` order defines the AZ slot. A node's `az` must be one of the `azs`, and the node uses
subnet slot `index(azs, node.az)`.

### 3b. `variables.tf` / `outputs.tf`
Already declared. Fill the output `value` lines with the resource attributes listed in the TODOs.

**Check:** validated from the root in Step 10 (no `init` inside a module).

## Step 4 - VPC peering (`modules/vpc-peering/`) - only used with DR

Peering is cross-region, so it needs **two providers**: `aws.requester` (primary) and
`aws.accepter` (DR). The wrapper maps them and gates the module with `count`.

1. `aws_vpc_peering_connection.this` (provider `aws.requester`):
   `vpc_id`, `peer_vpc_id`, `peer_region = var.accepter_region`, `auto_accept = false`.
2. `aws_vpc_peering_connection_accepter.this` (provider `aws.accepter`):
   `vpc_peering_connection_id`. **Do not set `auto_accept` for cross-region.**
3. `aws_route.requester_to_accepter` (provider `aws.requester`): primary private route table ->
   DR CIDR, target = peering id.
4. `aws_route.accepter_to_requester` (provider `aws.accepter`): DR private route table ->
   primary CIDR, target = peering id.
5. Both route resources need `depends_on` the accepter.

**Note:** Floci's cross-region peering support is not guaranteed. If the peering call fails with
`NotImplemented`, record the error - it means this step must be simulated or dropped for floci.

## Step 5 - Backup target and node IAM (`modules/pgbackrest-s3/`)

1. `aws_s3_bucket.backup` - `bucket = var.bucket_name`, `force_destroy = true` (lab only).
2. `aws_s3_bucket_public_access_block.backup` - all four flags `true`.
3. `aws_iam_role.pg_node` - trust policy for `ec2.amazonaws.com`.
4. `aws_iam_policy.pgbackrest` - `s3:ListBucket` on the bucket ARN; `s3:GetObject`,
   `s3:PutObject`, `s3:DeleteObject` on `"${bucket_arn}/*"`.
5. `aws_iam_role_policy_attachment.pgbackrest`.
6. `aws_iam_role_policy_attachment.ssm` - `arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore`.
   This is what lets you open a shell on a private DB node (Step 12).
7. `aws_iam_instance_profile.pg_node` - attach the role.

The DR nodes use the same instance profile. Only the bucket's region setting differs
(`repo1-s3-region` in `pgbackrest.conf.tpl`). The bucket is always in the primary region.

**Check:** `aws --endpoint-url $FLOCI iam list-instance-profiles` after Step 9.

## Step 6 - One DB cluster (`modules/pg-cluster/`)

The same module builds the primary cluster (`role = "primary"`) and the DR cluster
(`role = "standby"`). Every node is private.

### 6a. `main.tf`
Fill the `locals` first:
- `node_count`, `node_names` (from `var.nodes[*].name`).
- `az_index` - `index(var.azs, n.az)` for each node. This is the subnet slot for that node.
- `private_ips` - `cidrhost(var.private_subnet_cidrs[az_index[i]], 10)`: fixed IPs for etcd/patroni.
- `etcd_initial_cluster` - `name=http://<ip>:2380` joined with `,`.
- `etcd_client_hosts` - `<ip>:2379` joined with `,`. Patroni uses only this cluster's etcd.

Then the resources:
1. `data.aws_ami.pg_os` - pick an image floci provides (check with
   `aws --endpoint-url $FLOCI ec2 describe-images`).
2. `aws_security_group.pg`:
   - 22 from `var.vpc_cidr` only (the EC2 Instance Connect endpoint lives in the VPC). **Not** from the internet.
   - 5432 from `var.vpc_cidr` (app nodes, the NLB, same region) and from `var.peer_cidrs` (DR streams from here).
   - 8008 (Patroni REST, used by the NLB health check) and 2379-2380 (etcd) **only from `var.vpc_cidr`**.
   - Egress all (apt, pgbackrest, S3 via NAT).
3. `aws_instance.node` (count = `node_count`) - `subnet_id` = `private_subnet_ids[az_index[i]]`,
   `private_ip` = `private_ips[i]`, `vpc_security_group_ids`, `associate_public_ip_address = false`,
   `iam_instance_profile`, `user_data = templatefile(...)` and **`user_data_replace_on_change = false`**
   (decision 5). There are no ENIs or EIPs for DB nodes.

### 6b. Templates (`templates/`)
Terraform renders `${...}`, `%{ if }` and `%{ for }`. Shell variables inside them must be written as `$${VAR}`.
- `patroni.yml.tpl` - filled in as a reference. Check the `tags:` block (`nofailover` / `nosync`),
  `pg_hba` (peer CIDRs and VPC CIDR), and the `%{ if role == "standby" }` block (`standby_cluster`).
  Compare with `roles/pg_cluster/templates/patroni.yml.j2` in the Ansible project, and add the rest of
  `postgresql_parameters` from `roles/pg_cluster/defaults/main.yml`.
- `pgbackrest.conf.tpl` - `repo1-s3-bucket`, `repo1-s3-region`, and `repo1-s3-endpoint` for floci.
  The instance profile supplies credentials, so no keys go here.
- `bootstrap.sh.tpl` - fill TODO 1-6: install `postgresql-<ver>`, `etcd`, `patroni`, `pgbackrest`;
  write `/etc/patroni/patroni.yml` and `/etc/pgbackrest/pgbackrest.conf`; start etcd, then patroni.

### 6c. `variables.tf` / `outputs.tf`
Already declared. Outputs: `node_names`, `node_instance_ids`, `node_private_ips`.

**Check (floci-specific - verify early):**
```bash
docker ps --format '{{.Names}}\t{{.Ports}}' | grep floci-aws-ec2
# Floci EC2 nodes run as containers. If user_data does not run, configure the node by hand
# (see the floci limits table at the end).
```

## Step 6b - The DB VIP: internal NLB (`modules/pg-nlb/`)

This replaces the old "primary endpoint" idea. The NLB only sends traffic to the **Patroni leader**.

1. `aws_lb.writer` - `internal = true`, `load_balancer_type = "network"`, `subnets` = the primary
   **private** subnets (one per AZ).
2. `aws_lb_target_group.writer` - `protocol = "TCP"`, `port = 5432`, `target_type = "instance"`,
   `health_check` = **HTTP** on port **8008**, path **`/primary`**, matcher `200`.
   Patroni's REST API answers `200` only on the leader, so only the leader is healthy.
3. `aws_lb_target_group_attachment.writer` (count = number of DB nodes) - the instance ids from
   `pg-cluster`, port 5432.
4. `aws_lb_listener.writer` - TCP `5432` -> the target group.

**Output:** `writer_dns_name` is the VIP. It is used as the app's `DB_HOST` and as the DR standby's
`standby_cluster.host`.

**Check after Step 9:**
```bash
aws --endpoint-url $FLOCI elbv2 describe-target-health --target-group-arn <writer tg arn>
# Expect: only the Patroni leader is "healthy". The others are "unhealthy" (their /primary returns 503).
```

## Step 7 - Node.js app tier (`modules/app-tier/`)

Primary region only. Two app nodes behind an internet-facing ALB.

### 7a. `main.tf` - security groups and the ALB
1. `aws_security_group.alb` - ingress 80 from `var.alb_allowed_cidr`; egress to `app_port` in the VPC.
2. `aws_security_group.app` - ingress `app_port` **from the ALB security group** (a reference, not a CIDR),
   ingress 22 from `var.vpc_cidr` (EIC endpoint), egress all.
3. `aws_lb.app` - `internal = false`, `load_balancer_type = "application"`, subnets = **public** subnets.
4. `aws_lb_target_group.app` - HTTP `app_port`, health check `GET /health` matcher `200`.
5. `aws_lb_target_group_attachment.app` and `aws_lb_listener.app` (HTTP 80 -> target group).

### 7b. Two ENIs per app node
1. `aws_network_interface.app_public` (count 2) - subnet = **public** subnet in the node's AZ, app SG.
2. `aws_network_interface.app_private` (count 2) - subnet = **private** subnet in the same AZ, app SG.
3. `aws_eip.app` (count 2) - attached to the **public** ENI. Gives the app node a public IP for internet use.
4. `aws_instance.app` (count 2) - two `network_interface` blocks:
   - `device_index = 0` -> public ENI. The ALB registers the instance through this ENI.
   - `device_index = 1` -> private ENI. DB traffic goes out this way.
   - `user_data` from `templates/bootstrap.sh.tpl`, with `templatefile(".../app.env.tpl")` for the env file.

**Routing check on the node (after boot):**
```bash
ip route
# default via <public subnet gateway> dev eth0          <- internet and ALB replies (device 0)
# 10.1.10.0/24 dev eth1 proto kernel scope link ...     <- DB traffic leaves through the private ENI
```

### 7c. Templates
- `app.env.tpl` - `PORT`, `DB_HOST` (= `writer_dns_name`), `DB_PORT`, `DB_NAME`, `DB_USER`, `DB_PASSWORD`.
  Lab note: the password is in user_data, which can be read with `ec2:DescribeInstanceAttribute`.
  Production: fetch it from SSM Parameter Store at boot.
- `bootstrap.sh.tpl` - fill TODO 1-4: install Node.js, put the app in `/opt/app` (your `server.js` and
  `package.json`), write `/etc/app/app.env` (chmod 600), create a systemd unit with
  `EnvironmentFile=/etc/app/app.env`, and start it. The app must listen on `PORT` and answer `GET /health`.
  Write the app code yourself - it is not part of this Terraform.

**Check after Step 9:**
```bash
curl -s http://$(terraform output -raw app_url | sed 's#http://##')/health   # expect 200
```

## Step 8 - Platform wrapper (`modules/pg-platform/`)

This is the module the root calls. It hides all wiring.

| Module call | Count | When it exists |
|---|---|---|
| `backup`, `network_primary`, `pg_primary`, `pg_nlb`, `app_tier` | none | Always |
| `network_dr`, `pg_dr`, `peering` | `var.enable_dr ? 1 : 0` | Only when DR is enabled |

1. `variables.tf` - already declared. These are the user-facing inputs.
2. `main.tf`, in order:
   - `module "backup"` - provider `aws.primary`. Input `bucket_name = var.backup_bucket`.
   - `module "network_primary"` - provider `aws.primary`.
   - `module "pg_primary"` - provider `aws.primary`, `role = "primary"`, `nodes = var.primary_nodes`,
     `peer_cidrs = [var.dr_vpc_cidr]` (decision 3), `standby_host = ""`, instance profile and bucket from `backup`.
   - `module "pg_nlb"` - provider `aws.primary`. `target_instance_ids = module.pg_primary.node_instance_ids`,
     `subnet_ids` = primary private subnets.
   - `module "app_tier"` - provider `aws.primary`. `db_host = module.pg_nlb.writer_dns_name` (no separate input).
     `public_subnet_ids` and `private_subnet_ids` from `network_primary`.
   - `module "network_dr"` - `count = var.enable_dr ? 1 : 0`, provider `aws.dr`.
   - `module "pg_dr"` - `count = var.enable_dr ? 1 : 0`, provider `aws.dr`, `role = "standby"`,
     `nodes = var.dr_nodes`, **`standby_host = module.pg_nlb.writer_dns_name`**, `backup_region = var.primary_region`.
   - `module "peering"` - `count = var.enable_dr ? 1 : 0`, providers `aws.requester = aws.primary` and
     `aws.accepter = aws.dr`.
3. `outputs.tf` - fill the `value` lines. Use `flatten(module.pg_dr[*]...)` and `one(module.peering[*]...)`
   so DR outputs are `[]` / `null` when DR is off.

**Important:** `pg_dr` reads `pg_nlb` through `standby_host`, so Terraform builds the VIP first.

## Step 9 - Root wiring (`main.tf`, `outputs.tf`)

1. `main.tf` - pass every input listed in the TODO to `module "pg_platform"`. Keep the `providers` map.
2. `outputs.tf` - fill the `value` lines with `module.pg_platform.<output>`.

## Step 10 - Init, validate, plan, apply (primary + app, DR off)

```bash
cd tf-multi-region-pg-cluster
terraform fmt -recursive
terraform init -reconfigure      # backend + providers (Step 1 must be correct)
terraform validate               # catches missing args / wrong names
terraform plan -out=tfplan       # enable_dr = false: no DR resources in the plan
terraform apply tfplan
```

Expected with `enable_dr = false`:
- backup bucket and node IAM (role, policies, SSM attachment, instance profile);
- primary VPC: 6 subnets, IGW, NAT (with EIP), route tables, EIC endpoint;
- DB security group; 3 DB instances (**no** EIP, **no** public ENI);
- internal NLB, target group, 3 attachments, listener;
- app SGs, ALB, target group, listener, 2 app instances (2 public ENIs, 2 private ENIs, 2 EIPs);
- **no** `dr` VPC, no peering.

Fix errors in the order Terraform reports them. Typical ones:
- missing `# TODO` argument -> add it in the resource;
- `provider` not mapped in a module block -> add it in `pg-platform/main.tf`;
- `index(azs, node.az)` fails -> node `az` must be in `primary_azs` / `dr_azs`;
- the NLB name is longer than 32 characters -> shorten `name` in `pg-platform/main.tf`.

## Step 11 - Verify the infrastructure in floci

```bash
aws --endpoint-url $FLOCI ec2 describe-vpcs --region ap-south-1 --query 'Vpcs[].CidrBlock'
aws --endpoint-url $FLOCI ec2 describe-subnets --region ap-south-1 --query 'length(Subnets)'      # expect 6
aws --endpoint-url $FLOCI ec2 describe-nat-gateways --region ap-south-1
aws --endpoint-url $FLOCI ec2 describe-instances --region ap-south-1 \
  --query 'Reservations[].Instances[].{id:InstanceId,ip:PrivateIpAddress,pub:PublicIpAddress}'  # pub must be null for DB nodes
aws --endpoint-url $FLOCI elbv2 describe-load-balancers --region ap-south-1 --query 'LoadBalancers[].{n:LoadBalancerName,s:Scheme,dns:DNSName}'
aws --endpoint-url $FLOCI ec2 describe-vpcs --region ap-south-2 --query 'Vpcs[].CidrBlock'      # expect []
terraform output
```

## Step 12 - Reach the DB nodes from your laptop (SSM / EC2 Instance Connect)

DB nodes have no public IP and no open SSH port. Use one of these.

### 12a. Open a shell with SSM
```bash
INSTANCE=$(terraform output -json primary_instance_ids | jq -r '.[0]')   # pg1
aws ssm start-session --target "$INSTANCE" --region ap-south-1
```

### 12b. Open a shell with EC2 Instance Connect (SSH through the private endpoint)
```bash
aws ec2-instance-connect ssh --instance-id "$INSTANCE" --connection-type eice --region ap-south-1
```

### 12c. Use psql from your laptop through the VIP
SSM can forward a local port to the NLB, so psql goes to the **leader** without knowing which node it is:
```bash
VIP=$(terraform output -raw db_writer_endpoint)
aws ssm start-session --target "$INSTANCE" --region ap-south-1 \
  --document-name AWS-StartPortForwardingSessionToRemoteHost \
  --parameters "{\"host\":[\"$VIP\"],\"portNumber\":[\"5432\"],\"localPortNumber\":[\"5432\"]}"

# in a second terminal on your laptop
psql "host=localhost port=5432 user=postgres dbname=postgres"
```

### 12d. Check the cluster from inside a node
```bash
# on any DB node (through 12a)
patronictl -c /etc/patroni/patroni.yml list        # one Leader, two Replicas (pg3 nosync)
sudo -u postgres pgbackrest --stanza=<cluster_name> check
```

## Step 13 - Failover test through the VIP

This checks decision 7 and 11: the app keeps working after the leader moves.

```bash
# on the leader (through 12a): move the leader to another node
patronictl -c /etc/patroni/patroni.yml switchover <cluster_name> --leader <current-leader> --candidate <pg2-or-pg3> --force
patronictl -c /etc/patroni/patroni.yml list                              # new Leader

# from your laptop: the app still answers, because the NLB now routes to the new leader
curl -s http://<alb_dns>/health
```

Note: `pg3` is `nofailover`, so it is never picked as the new leader automatically. You can still pick it
with `--candidate` for a manual switchover test.

## Step 14 - Enable DR later (`enable_dr = true`)

Do this only when you are ready for DR. The primary and the app keep running while you do it.

### 14a. Set the DR input
In `terraform.tfvars`:
```hcl
enable_dr = true
```
That is all. The DR standby reads the VIP (`writer_dns_name`) by itself.

### 14b. Check that the plan only ADDS resources
```bash
terraform plan -var enable_dr=true -out=tfplan-dr

# Lists every change that is NOT a plain create. The expected output is EMPTY.
# Any line here (update, replace, destroy) on a primary DB node, the NLB, the app tier, the bucket or the
# primary SG is a bug: stop.
terraform show -json tfplan-dr | jq -r \
  '.resource_changes[] | select(.change.actions != ["create"] and .change.actions != ["no-op"]) | "\(.change.actions|join(",")) \(.address)"'
```
The only expected change to existing primary state is the new route in the primary private route table
(from the peering module). Everything else is new DR resources.

### 14c. Apply
```bash
terraform apply tfplan-dr
```

### 14d. Create the standby slot on the PRIMARY leader
The slot must exist before the DR cluster streams. Find the leader and run the same command the DR failover guide uses
(`<cluster_name>` = `docpg-cls1`):
```bash
patronictl -c /etc/patroni/patroni.yml list
patronictl -c /etc/patroni/patroni.yml edit-config <cluster_name> --force \
  --set "slots.standby_cluster_slot.type=physical"
psql -h 127.0.0.1 -U postgres -c "SELECT slot_name, slot_type, active FROM pg_replication_slots;"
```

### 14e. Point the DR cluster at the slot
On a **DR** node, once `patronictl list` shows the standby leader:
```bash
patronictl -c /etc/patroni/patroni.yml edit-config <cluster_name> --force \
  --set "standby_cluster.primary_slot_name=standby_cluster_slot"
```

### 14f. Verify streaming
```bash
# on the primary leader: the DR standby leader should appear as a walsender
psql -h 127.0.0.1 -U postgres -c "SELECT client_addr, state, sync_state FROM pg_stat_replication;"
# on the DR node
patronictl -c /etc/patroni/patroni.yml list       # Standby Leader, state streaming
```

### 14g. Adding more DR nodes later (optional)
Add `pg5` (and `pg6`) to `dr_nodes` and run `terraform apply`. Each new node is a replica of the standby
leader. etcd member changes must be done with `etcdctl member add`, as in the Ansible project's
`playbook-add-replicas.yml`. Terraform does not change the etcd cluster of a running DR cluster.

## Step 15 - Disable DR again

Do the slot cleanup **first**. A physical slot with no consumer keeps WAL on the primary.

1. On the primary leader, remove the slot:
   ```bash
   patronictl -c /etc/patroni/patroni.yml edit-config <cluster_name> --force \
     --set "slots.standby_cluster_slot=null"
   psql -h 127.0.0.1 -U postgres -c "SELECT slot_name FROM pg_replication_slots;"   # must be empty
   ```
2. In `terraform.tfvars` set `enable_dr = false`.
3. `terraform plan -out=tfplan-nodr` and check that only the DR resources and the primary route are removed.
4. `terraform apply tfplan-nodr`.

## Step 16 - Tear down everything

```bash
terraform destroy       # run Step 15 first so the primary slot is gone
```

`force_destroy` in Step 5 lets the S3 bucket be removed with its contents.

## Decisions to review

| Topic | What I chose | Alternative |
|---|---|---|
| NAT gateway | One NAT in AZ 1 for the whole VPC (cheap, lab) | One NAT per AZ for production (no single-AZ dependency) |
| App DB password | In user_data (`app.env`) for the lab | SSM Parameter Store, fetched at boot |
| ALB access | `alb_allowed_cidr` = your laptop | `0.0.0.0/0` for a public demo |
| Reader endpoint | Not built yet | A second NLB on `/replica` for read traffic |
| Client IP at the DB | NLB keeps the app's private IP (instance targets). `pg_hba` already allows the VPC CIDR | None needed |

## Known floci limits to check (record what you find)

| Feature | Needed for | If floci fails |
|---|---|---|
| Cross-region peering | Step 4, Step 14 | Note the error; test the primary alone |
| `user_data` execution on EC2 | Step 6, Step 7 bootstrap | Configure nodes by hand through the container |
| NAT gateway | Step 3 (DB and app outbound) | Use an EC2 instance as a NAT, or skip package install and pre-bake an image |
| Elastic IPs and secondary ENIs | Step 7 (app nodes) | Check `describe-addresses` / `describe-network-interfaces` after apply |
| Network Load Balancer (`elbv2`, TCP listener, health check) | Step 6b (DB VIP), Step 14 standby | The VIP is required for the app and DR. Without it, point the app at the leader's private IP for a lab test only |
| Application Load Balancer (`elbv2`) | Step 7 | Test the app on port 3000 directly from the app node's public IP |
| EC2 Instance Connect endpoint | Step 12b | Use SSM only (Step 12a) |
| SSM Session Manager | Step 12a, 12c | Use a bastion-style SSH setup if you must; not recommended |
| S3 gateway VPC endpoint | Step 3 | Skip it; pgbackrest uses NAT |
| pgbackrest reaching floci from inside a node | Step 6 `pgbackrest.conf` | Use the floci container/host address reachable from the node, not `localhost` |
