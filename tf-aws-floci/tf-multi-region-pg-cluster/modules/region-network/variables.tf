# STEP 3 - inputs of region-network

variable "name" {
  description = "Name prefix for tags, e.g. pg-cluster-primary"
  type        = string
}

variable "vpc_cidr" {
  description = "VPC CIDR, e.g. 10.1.0.0/16"
  type        = string
}

variable "azs" {
  description = "AZs to spread subnets across (3 values)"
  type        = list(string)
}
