variable "name_prefix" {
  description = "Prefix for all Roles Anywhere resource names."
  type        = string
  default     = "onprem"
}

variable "ca_certificate" {
  description = "PEM-encoded CA certificate (ca.crt) used as the trust anchor. Public certificate only, never the key."
  type        = string
}

# Dummy CNs for now. Replace with the real on-prem device CN when devices are provisioned.
variable "cn_pgbackrest" {
  description = "List of Certificate CN allowed to assume the pgbackrest role."
  type        = list(string)
  default     = ["dummy-onprem-pgbackrest"]
}

variable "cn_admin" {
  description = "List of Certificate CN allowed to assume the admin role."
  type        = list(string)
  default     = ["dummy-onprem-admin"]
}

variable "cn_rds" {
  description = "List of Certificate CN allowed to assume the RDS/Aurora IAM role."
  type        = list(string)
  default     = ["dummy-onprem-rds"]
}

variable "pgbackrest_bucket_name" {
  description = "Existing S3 bucket used by pgbackrest."
  type        = string
}

variable "pgbackrest_prefix" {
  description = "Key prefix inside the bucket that pgbackrest may use."
  type        = string
  default     = "pgbackrest"
}

variable "rds_db_user" {
  description = "PostgreSQL user that has the rds_iam role granted."
  type        = string
  default     = "app_iam_user"
}

variable "rds_dbi_resource_ids" {
  description = "RDS DbiResourceId (db-XXXX) or Aurora cluster resource id (cluster-XXXX) values. [\"*\"] allows all; narrow it when known."
  type        = list(string)
  default     = ["*"]
}
