# STEP 6 - inputs of pg-cluster (one cluster in one region)

variable "role" {
  description = "primary (leader cluster) or standby (DR cluster, streams from the primary NLB)"
  type        = string
  validation {
    condition     = contains(["primary", "standby"], var.role)
    error_message = "role must be \"primary\" or \"standby\"."
  }
}

variable "cluster_name" {
  description = "Patroni scope and pgBackRest stanza"
  type        = string
}

variable "pg_version" {
  type = number
}

variable "nodes" {
  description = "Cluster members. Index order = AZ order. nofailover/nosync map to Patroni tags."
  type = list(object({
    name       = string
    az         = string
    nofailover = bool
    nosync     = bool
  }))
}

variable "instance_type" {
  type = string
}

variable "vpc_id" {
  type = string
}

variable "vpc_cidr" {
  type = string
}

variable "azs" {
  type = list(string)
}

variable "private_subnet_ids" {
  type = list(string)
}

variable "private_subnet_cidrs" {
  type = list(string)
}

variable "peer_cidrs" {
  description = "CIDR of the other region's VPC (replication allowed from here)"
  type        = list(string)
}

variable "instance_profile_name" {
  type = string
}

variable "backup_bucket" {
  type = string
}

variable "backup_region" {
  description = "Region the S3 bucket lives in (pgbackrest repo1-s3-region)"
  type        = string
}

variable "standby_host" {
  description = "Standby role only: primary writer endpoint (internal NLB DNS name). Empty for primary."
  type        = string
  default     = ""
}

variable "db_superuser_password" {
  type      = string
  sensitive = true
}

variable "replication_password" {
  type      = string
  sensitive = true
}
