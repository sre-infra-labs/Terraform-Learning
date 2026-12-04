variable "instance_type" {
  description = "Type of instance we want to create"
  type = string
  # default = "t2.micro"

  validation {
    condition = var.instance_type=="t2.micro" || var.instance_type=="t3.micro"
    error_message = "Only t2 and t3 micro allowed"
  }
}

# variable "root_volume_size" {
#   description = "Size in gb for root disk volume"
#   type = number
#   default = 10

#   validation {
#     condition = var.root_volume_size <= 30
#     error_message = "Disk size should be less than equal to 30 gb"
#   }
# }

# variable "root_volume_type" {
#   type = string
#   description = "Type of ebs disk for root volume"
#   default = "gp2"
# }

variable "root_volume_config" {
  type = object({
    v_size = number
    v_type = string
  })
  # default = {
  #   v_size = 20
  #   v_type = "gp2"
  # }

  description = <<-EOT
    Root disk volume configuration:
    - v_size: Size in GB for root disk volume
    - v_type: Type of EBS disk for root volume (e.g., gp2, gp3)
  EOT

  validation {
    condition     = var.root_volume_config.v_size <= 20 && contains(["gp2", "gp3"], var.root_volume_config.v_type)
    error_message = "Volume size must be 20 GB or less, and v_type must be a valid EBS volume type."
  }

}

variable "additional_tags" {
  type = map(string) # expecting key=value format
  default = {}
}

