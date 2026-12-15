variable "instance_name" {
  description = "ec2 instance name"
  type = string

  validation {
    condition     = length(var.instance_name) >= 5
    error_message = "ec2 instance name should be more than 5 characters long."
  }
}

variable "ami" {
  description = "ec2 instance ami to be used"
  type = string
  default = "ami-0593d733c2fc5bd2e" # Amazon Linux 2 AMI

  validation {
    condition     = length(var.ami) >= 5
    error_message = "ec2 instance ami should be more than 5 characters long."
  }
}

variable "owner" {
  description = "instance owner email id"
  type = string

  validation {
    condition = can(regex("^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\\.[a-zA-Z]{2,}$", var.owner))
    error_message = "owner must have a valid email address."
  }
}

variable "instance_type" {
  description = "ec2 instance type"
  type = string
  default = "t2.micro"

  validation {
    condition = length(var.instance_type) > 5
    error_message = "instance_type should be more than 5 characters"
  }
}

variable "ssh_key_name" {
  description = "ssh key name"
  type = string
  default = "ssh-key"
}

variable "vpc" {
  description = "vpc name"
  type = string
  default = "my-vpc"
}

variable "vpc_subnets" {
  description = "list of existing subnet names for ec2 instance"
  type = list(string)
  default = ["private-subnet-az1","public-subnet-az2"]

  validation {
    condition = length(var.vpc_subnets) > 0
    error_message = "The vpc_subnets list must contain at least one item."
  }
}

variable "user_data" {
  description = "user data code block to execute on ec2 instance"
  type = string
  default = null
}

variable "private_sgs" {
  description = "security groups to attach to private subnet"
  type = list(string)
}

variable "public_sgs" {
  description = "security groups to attach to public subnet"
  type = list(string)
  default = []
}

variable "private_ports" {
  description = "ports to open on private subnet"
  type = list(string)
  default = []
}

variable "public_ports" {
  description = "ports to open on public subnet"
  type = list(string)
  default = []
}

