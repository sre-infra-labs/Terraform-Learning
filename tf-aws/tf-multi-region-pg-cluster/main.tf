# STEP 8 - root module: only wires the wrapper module.
# All VPC, NLB, app tier, backup and Postgres details are hidden inside modules/pg-platform.
# DR is switched by var.enable_dr; the same call works for "primary + app" and "primary + app + DR".

module "pg_platform" {
  source = "./modules/pg-platform"

  providers = {
    aws.primary = aws.primary
    aws.dr      = aws.dr
  }

  # TODO: pass every input the wrapper needs, e.g.
  # primary_region        = var.primary_region
  # dr_region             = var.dr_region
  # primary_vpc_cidr      = var.primary_vpc_cidr
  # dr_vpc_cidr           = var.dr_vpc_cidr
  # primary_azs           = var.primary_azs
  # dr_azs                = var.dr_azs
  # primary_nodes         = var.primary_nodes
  # dr_nodes              = var.dr_nodes
  # enable_dr             = var.enable_dr
  # instance_type         = var.instance_type
  # cluster_name          = var.cluster_name
  # pg_version            = var.pg_version
  # backup_bucket         = var.backup_bucket_name
  # db_superuser_password = var.db_superuser_password
  # replication_password  = var.replication_password
  # app_nodes             = var.app_nodes
  # app_instance_type     = var.app_instance_type
  # app_port              = var.app_port
  # alb_allowed_cidr      = var.alb_allowed_cidr
  # db_name               = var.db_name
  # db_user               = var.db_user
  # db_app_password       = var.db_app_password
}
