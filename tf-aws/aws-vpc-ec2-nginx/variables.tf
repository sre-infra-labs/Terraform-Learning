variable "region" {
  description = "The AWS region to deploy resources in"
  type        = string
  default     = "ap-south-1"
}

variable "ssh_key" {
  description = "EC2 Instance Key Pair"
  type = string
  default = "mumbai-key"
}
