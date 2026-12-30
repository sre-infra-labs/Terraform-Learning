variable "instance_name" {
  description = "ec2 instance name"
  type        = string

  validation {
    condition     = length(var.instance_name) >= 5
    error_message = "ec2 instance name should be more than 5 characters long."
  }
}

variable "ami" {
  description = "ec2 instance ami to be used"
  type        = string
  default     = "ami-0593d733c2fc5bd2e" # Amazon Linux 2 AMI

  validation {
    condition     = length(var.ami) >= 5
    error_message = "ec2 instance ami should be more than 5 characters long."
  }
}

variable "owner" {
  description = "instance owner email id"
  type        = string

  validation {
    condition     = can(regex("^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\\.[a-zA-Z]{2,}$", var.owner))
    error_message = "owner must have a valid email address."
  }
}

variable "instance_type" {
  description = "ec2 instance type"
  type        = string
  default     = "t2.micro"

  validation {
    condition     = length(var.instance_type) > 5
    error_message = "instance_type should be more than 5 characters"
  }
}

variable "ssh_key_name" {
  description = "ssh key name"
  type        = string
  default     = "ssh-key"

  validation {
    condition     = var.ssh_key_name != null ? length(trimspace(var.ssh_key_name)) > 0 : false
    error_message = "ssh_key_name must not be null or empty."
  }
}

variable "vpc" {
  description = "vpc name"
  type        = string
  default     = "my-vpc"

  validation {
    condition     = var.vpc != null ? length(trimspace(var.vpc)) > 0 : false
    error_message = "vpc must not be null or empty."
  }
}

variable "vpc_subnet" {
  description = "Existing subnet name for ec2 instance"
  type        = string
  default     = "private-subnet-az1"

  validation {
    condition     = var.vpc_subnet != null ? length(trimspace(var.vpc_subnet)) > 0 : false
    error_message = "vpc_subnet must not be null or empty."
  }
}

variable "user_data" {
  description = "user data code block to execute on ec2 instance"
  type        = string
  default     = null
}

variable "wait_for_status_checks" {
  description = "After create, wait up to 300s for EC2 2/2 status checks. Set false on floci, where the wait is not needed."
  type        = bool
  default     = true
}

variable "ssh_port_check" {
  description = "After create, fail unless TCP port 22 on the private IP opens within 180s. Set true on floci."
  type        = bool
  default     = false
}

variable "ansible_password" {
  description = "Password for the ec2-user login (optional; set via TF_VAR_ansible_password)"
  type        = string
  default     = null
  sensitive   = true
}

variable "iam_instance_profile" {
  description = "Name of an existing IAM instance profile to attach (e.g. pgbackrest-on-ec2-access-s3-profile). null = none."
  type        = string
  default     = null
}

variable "sgs" {
  description = "List of existing security groups to attach to primary nic."
  type        = list(string)
  default     = []
}

variable "ports_to_open" {
  description = "Map of CIDR blocks to maps of rule names and protocol/port strings (e.g., \"tcp/5432\")."
  type        = map(map(string))
  default     = null

  # default = {
  #   "0.0.0.0/0" = {
  #     "postgres" = "tcp/5432"
  #     "ssh"      = "tcp/22"
  #   }
  # }

  # validation {
  #   condition     = var.ports_to_open != null ? length(var.ports_to_open) > 0 : false
  #   error_message = "ports_to_open must not be null or empty."
  # }
}

# variable "pg_major_version" {
#   description = "PostgreSQL major version (e.g., 14, 15, 16, 17, 18)"
#   type        = string
#   default     = null

#   validation {
#     condition     = var.pg_major_version == null ? true : can(regex("^[0-9]{2}$", var.pg_major_version))
#     error_message = "PostgreSQL Version should be 2 digit number (14, 15, ...)."
#   }
# }




