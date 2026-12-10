variable "endpoint" {
  type    = string
  default = "http://localhost:4566"
}

variable "region" {
  description = "The AWS region to deploy resources in"
  type        = string
  default     = "ap-south-1"
}
