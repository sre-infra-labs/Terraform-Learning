# STEP 7 - wrapper module. Callers see only variables.tf / outputs.tf.
# Everything below is internal wiring.
#
# Always-on (primary region):  backup, network_primary, pg_primary, pg_nlb (DB "VIP"), app_tier
# Optional (DR, enable_dr):    network_dr, pg_dr, peering
# Turning enable_dr on must only ADD resources. Check the plan (README Step 12).

terraform {
  required_providers {
    aws = {
      source                = "hashicorp/aws"
      version               = "~> 6.0"
      configuration_aliases = [aws.primary, aws.dr]
    }
  }
}

# 1) Backup bucket + node IAM (SSM + pgbackrest) - primary region, always
module "backup" {
  source = "../pgbackrest-s3"

  providers = {
    aws = aws.primary
  }

  # TODO: bucket_name = var.backup_bucket
}

# 2) Network - primary region, always (VPC, subnets, IGW, NAT, EIC endpoint)
module "network_primary" {
  source = "../region-network"

  providers = {
    aws = aws.primary
  }

  # TODO: name = "${var.cluster_name}-primary", vpc_cidr = var.primary_vpc_cidr, azs = var.primary_azs
}

# 3) Primary Postgres cluster, always (private nodes only)
module "pg_primary" {
  source = "../pg-cluster"

  providers = {
    aws = aws.primary
  }

  # TODO: role = "primary", nodes = var.primary_nodes
  # TODO: cluster_name, pg_version, instance_type
  # TODO: vpc_id, vpc_cidr, azs, private_subnet_ids, private_subnet_cidrs (from network_primary)
  # TODO: peer_cidrs = [var.dr_vpc_cidr]   <- known even when DR is off: replication rules are rendered now
  # TODO: instance_profile_name, backup_bucket (from backup), backup_region = var.primary_region
  # TODO: standby_host = ""                <- primary never has a standby host
  # TODO: db_superuser_password, replication_password
}

# 4) DB "VIP": internal NLB in front of the Patroni leader (primary region, always)
module "pg_nlb" {
  source = "../pg-nlb"

  providers = {
    aws = aws.primary
  }

  # TODO: name = "${var.cluster_name}-writer"
  # TODO: vpc_id, subnet_ids = network_primary.private_subnet_ids
  # TODO: target_instance_ids = module.pg_primary.node_instance_ids
}

# 5) Node.js app tier: ALB (public) + 2 app nodes (public + private ENI) - primary region, always
module "app_tier" {
  source = "../app-tier"

  providers = {
    aws = aws.primary
  }

  # TODO: name = "${var.cluster_name}-app", vpc_id, vpc_cidr, azs
  # TODO: public_subnet_ids = network_primary.public_subnet_ids
  # TODO: private_subnet_ids = network_primary.private_subnet_ids
  # TODO: app_nodes = var.app_nodes, instance_type = var.app_instance_type, app_port = var.app_port
  # TODO: alb_allowed_cidr = var.alb_allowed_cidr
  # TODO: db_host = module.pg_nlb.writer_dns_name, db_port = 5432, db_name, db_user, db_password
}

# 6) DR network - only when enable_dr
module "network_dr" {
  source = "../region-network"
  count  = var.enable_dr ? 1 : 0

  providers = {
    aws = aws.dr
  }

  # TODO: name = "${var.cluster_name}-dr", vpc_cidr = var.dr_vpc_cidr, azs = var.dr_azs
}

# 7) DR Postgres cluster (role = standby) - only when enable_dr
module "pg_dr" {
  source = "../pg-cluster"
  count  = var.enable_dr ? 1 : 0

  providers = {
    aws = aws.dr
  }

  # TODO: role = "standby", nodes = var.dr_nodes
  # TODO: vpc_id, vpc_cidr, azs, private_subnet_ids, private_subnet_cidrs (from network_dr[0])
  # TODO: peer_cidrs = [var.primary_vpc_cidr]
  # TODO: standby_host = module.pg_nlb.writer_dns_name   <- the VIP; no separate input needed
  # TODO: backup_region = var.primary_region  (bucket stays in primary region)
  # TODO: instance_profile_name, backup_bucket, pg_version, cluster_name, instance_type
  # TODO: db_superuser_password, replication_password
}

# 8) Cross-region peering + routes - only when enable_dr
module "peering" {
  source = "../vpc-peering"
  count  = var.enable_dr ? 1 : 0

  providers = {
    aws.requester = aws.primary
    aws.accepter  = aws.dr
  }

  # TODO: requester_region = var.primary_region, requester_vpc_id, requester_cidr = var.primary_vpc_cidr,
  #       requester_route_table_id (network_primary.private_route_table_id)
  # TODO: accepter_region = var.dr_region, accepter_vpc_id, accepter_cidr = var.dr_vpc_cidr,
  #       accepter_route_table_id (network_dr[0].private_route_table_id)
}
