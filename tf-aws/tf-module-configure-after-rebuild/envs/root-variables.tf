variable "endpoint" {
  type    = string
  default = "http://localhost:4566"
}

variable "region" {
  description = "The AWS region to deploy resources in"
  type        = string
  default     = "ap-south-1"
}

variable "owner_email" {
  description = "Email id of resource owner"
  type = string
  default = "ajay.dwivedi2007@gmail.com"
}

variable "s3_bucket" {
  description = "global s3 bucket to keep objects"
  type = string
  default = "backups--ajaydwivedi"
}

variable "ssh_key_name" {
  description = "s3 ssh key-pair name"
  type = string
  default = "ssh-key"
}

# Supply the CA certificate via environment, never commit it:
#   export TF_VAR_ca_certificate="$(cat ~/.ssh/ca-certificates/ca.crt)"

variable "ca_certificate" {
  description = "PEM CA certificate (ca.crt) for the Roles Anywhere trust anchor. Set via TF_VAR_ca_certificate."
  type        = string
}

