# STEP 2 - root input variables. Values go in terraform.tfvars (copy from terraform.tfvars.example).

variable "floci_endpoint" {
  description = "Floci AWS emulator endpoint"
  type        = string
  default     = "http://localhost:4566"
}

variable "primary_region" {
  description = "Primary region (primary DB cluster, DB VIP, app tier: always deployed)"
  type        = string
  # TODO: value in tfvars (ap-south-1)
}

variable "dr_region" {
  description = "DR region (optional DB standby cluster)"
  type        = string
  # TODO: value in tfvars (ap-south-2)
}

variable "primary_vpc_cidr" {
  description = "VPC CIDR for primary region"
  type        = string
  # TODO: 10.1.0.0/16
}

variable "dr_vpc_cidr" {
  description = "VPC CIDR for DR region. Reserved even when enable_dr = false (primary pg_hba and SG are rendered with it)."
  type        = string
  # TODO: 10.2.0.0/16
}

variable "primary_azs" {
  description = "AZs of the primary VPC. Subnets are created in this order (index = AZ slot)."
  type        = list(string)
  # TODO: 3 AZs of ap-south-1
}

variable "dr_azs" {
  description = "AZs of the DR VPC. Subnets are created in this order (index = AZ slot)."
  type        = list(string)
  # TODO: 3 AZs of ap-south-2
}

# Primary nodes - mirrors hosts.yml primary_cluster (pg1 leader-candidate, pg2 sync, pg3 nosync + nofailover)
variable "primary_nodes" {
  description = "Primary cluster nodes. Each node's az must be one of primary_azs."
  type = list(object({
    name       = string
    az         = string
    nofailover = bool
    nosync     = bool
  }))
  # TODO: 3 entries in tfvars (see terraform.tfvars.example)
}

variable "enable_dr" {
  description = "false = primary only (default). true = create the DR VPC, DR nodes and peering. Can be switched later."
  type        = bool
  default     = false
}

# DR nodes - mirrors hosts.yml standby_cluster (pg4 = standby leader; pg5/pg6 optional replicas)
variable "dr_nodes" {
  description = "DR standby cluster nodes. First entry is the standby leader. Must be non-empty when enable_dr = true."
  type = list(object({
    name       = string
    az         = string
    nofailover = bool
    nosync     = bool
  }))
  default = []
}

variable "instance_type" {
  description = "EC2 instance type for DB nodes"
  type        = string
}

variable "cluster_name" {
  description = "Patroni scope and pgBackRest stanza name (same on primary and DR, like hosts.yml)"
  type        = string
}

variable "pg_version" {
  description = "PostgreSQL major version"
  type        = number
  # TODO: 18 (hosts.yml uses 18; keep the same for both clusters)
}

variable "backup_bucket_name" {
  description = "S3 bucket used by pgbackrest"
  type        = string
}

variable "db_superuser_password" {
  description = "Postgres superuser password (pass with TF_VAR_db_superuser_password)"
  type        = string
  sensitive   = true
}

variable "replication_password" {
  description = "Postgres replication user password (pass with TF_VAR_replication_password)"
  type        = string
  sensitive   = true
}

# App tier - Node.js nodes behind an ALB (primary region)
variable "app_nodes" {
  description = "Node.js app nodes (two, in different AZs). Each az must be one of primary_azs."
  type = list(object({
    name = string
    az   = string
  }))
  # TODO: 2 entries in tfvars
}

variable "app_instance_type" {
  description = "EC2 instance type for app nodes"
  type        = string
}

variable "app_port" {
  description = "Port the Node.js app listens on"
  type        = number
  default     = 3000
}

variable "alb_allowed_cidr" {
  description = "Who may open the ALB on port 80 (your laptop IP /32, or 0.0.0.0/0 for a public demo)"
  type        = string
}

variable "db_name" {
  description = "Application database name"
  type        = string
  default     = "dba"
}

variable "db_user" {
  description = "Application database user"
  type        = string
  default     = "dba_rw"
}

variable "db_app_password" {
  description = "Password of the application DB user (pass with TF_VAR_db_app_password)"
  type        = string
  sensitive   = true
}
