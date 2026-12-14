# STEP 7 - public inputs of the platform module (the only interface users see)

variable "primary_region" {
  type = string
}

variable "dr_region" {
  type = string
}

variable "primary_vpc_cidr" {
  type = string
}

variable "dr_vpc_cidr" {
  type = string
}

variable "primary_azs" {
  type = list(string)
}

variable "dr_azs" {
  type = list(string)
}

variable "cluster_name" {
  type = string
}

variable "pg_version" {
  type = number
}

variable "instance_type" {
  type = string
}

variable "backup_bucket" {
  type = string
}

variable "enable_dr" {
  type    = bool
  default = false
}

variable "primary_nodes" {
  type = list(object({
    name       = string
    az         = string
    nofailover = bool
    nosync     = bool
  }))
}

variable "dr_nodes" {
  type = list(object({
    name       = string
    az         = string
    nofailover = bool
    nosync     = bool
  }))
  default = []
}

variable "app_nodes" {
  type = list(object({
    name = string
    az   = string
  }))
}

variable "app_instance_type" {
  type = string
}

variable "app_port" {
  type    = number
  default = 3000
}

variable "alb_allowed_cidr" {
  type = string
}

variable "db_name" {
  type = string
}

variable "db_user" {
  type = string
}

variable "db_app_password" {
  type      = string
  sensitive = true
}

variable "db_superuser_password" {
  type      = string
  sensitive = true
}

variable "replication_password" {
  type      = string
  sensitive = true
}
