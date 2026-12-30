variable "endpoint" {
  type    = string
  default = "http://localhost:4566"
}

variable "region" {
  description = "The AWS region to deploy resources in"
  type        = string
  default     = "ap-south-1"
}

variable "vpc" {
  description = "The VPC to use for resource creation"
  type = string
  default = "my-vpc"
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

# Set with: export TF_VAR_ansible_password='...'
# Later, replace with a Secrets Manager lookup.
variable "ansible_password" {
  description = "Password for the ec2-user login on the instance (optional)"
  type        = string
  default     = null
  sensitive   = true
}

