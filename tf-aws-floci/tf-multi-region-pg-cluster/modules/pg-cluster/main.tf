# STEP 6 - one Postgres cluster (primary OR standby/DR) in one region.
# Every DB node is PRIVATE: one ENI in a private subnet, no public IP, no Elastic IP.
# Access from your laptop: SSM Session Manager or EC2 Instance Connect (see README Step 11).
# Clients (the Node.js app) reach the leader through the internal NLB in modules/pg-nlb.
#
# Lifecycle rule: user_data is a one-time bootstrap. user_data_replace_on_change = false so that
# editing a template never replaces a running DB node. Later config goes through patronictl.

terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

locals {
  # TODO: node_count     = length(var.nodes)
  # TODO: node_names     = [for n in var.nodes : n.name]                 -> pg1, pg2, pg3 (or pg4 ...)
  # TODO: az_index       = [for n in var.nodes : index(var.azs, n.az)]   -> subnet slot in the same AZ
  # TODO: private_ips    = [for i in range(local.node_count) : cidrhost(var.private_subnet_cidrs[local.az_index[i]], 10)]
  # TODO: etcd_initial_cluster = join(",", [for i in range(local.node_count) : "${local.node_names[i]}=http://${local.private_ips[i]}:2380"])
  # TODO: etcd_client_hosts    = join(",", [for ip in local.private_ips : "${ip}:2379"])
}

# Data source: image with a PostgreSQL-capable OS (check what floci provides)
data "aws_ami" "pg_os" {
  # TODO: most_recent = true, owners, filter { name = "name", values = [...] }
}

# Security group for DB nodes. Nothing is open to the internet.
resource "aws_security_group" "pg" {
  # TODO: name, description, vpc_id = var.vpc_id
  # TODO: ingress 22/tcp          from var.vpc_cidr       (EC2 Instance Connect endpoint lives in the VPC)
  # TODO: ingress 5432/tcp        from var.vpc_cidr       (app nodes and the NLB, same region)
  # TODO: ingress 5432/tcp        from each of var.peer_cidrs   (DR cluster streams from here)
  # TODO: ingress 8008/tcp        patroni REST, from var.vpc_cidr ONLY (the NLB health check uses it)
  # TODO: ingress 2379-2380/tcp   etcd, from var.vpc_cidr ONLY (each region has its own etcd)
  # TODO: egress all              (apt, pgbackrest, S3 via NAT)
  # TODO: tags
}

# The database nodes: one ENI each, in the AZ given by the node spec, no public IP.
resource "aws_instance" "node" {
  count = local.node_count

  # TODO: ami                    = data.aws_ami.pg_os.id
  # TODO: instance_type          = var.instance_type
  # TODO: subnet_id              = var.private_subnet_ids[local.az_index[count.index]]
  # TODO: private_ip             = local.private_ips[count.index]
  # TODO: vpc_security_group_ids = [aws_security_group.pg.id]
  # TODO: associate_public_ip_address = false
  # TODO: iam_instance_profile   = var.instance_profile_name
  # TODO: user_data = templatefile("${path.module}/templates/bootstrap.sh.tpl", {
  #         node_name       = local.node_names[count.index]
  #         node_ip         = local.private_ips[count.index]
  #         role            = var.role
  #         cluster_name    = var.cluster_name
  #         pg_version      = var.pg_version
  #         etcd_initial    = local.etcd_initial_cluster
  #         patroni_yml     = templatefile("${path.module}/templates/patroni.yml.tpl", {
  #                             role, cluster_name, node_name, node_ip, pg_version, vpc_cidr,
  #                             nofailover = var.nodes[count.index].nofailover,
  #                             nosync     = var.nodes[count.index].nosync,
  #                             etcd_hosts = local.etcd_client_hosts,
  #                             peer_cidrs = var.peer_cidrs,
  #                             standby_host = var.standby_host,
  #                             db_superuser_password, replication_password })
  #         pgbackrest_conf = templatefile("${path.module}/templates/pgbackrest.conf.tpl", {
  #                             backup_bucket, backup_region, cluster_name, pg_version })
  #       })
  # TODO: user_data_replace_on_change = false   <- see the lifecycle rule at the top
  # TODO: tags = { Name = local.node_names[count.index] }
}
