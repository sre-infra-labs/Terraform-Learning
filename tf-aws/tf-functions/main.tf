# https://developer.hashicorp.com/terraform/language/functions
terraform {}

locals {
  value = "Hello World!"
}

variable "string_list" {
  type = list(string)
  default = [ "srv1", "srv2", "srv3", "srv1" ]
}

output "result" {
  # value = lower(local.value)
  # value = startswith(local.value,"Hello")
  # value = split(" ", local.value)
  # value = min(1, 2, 3, 4, 5)
  # value = abs(-15)
  # value = length(var.string_list)
  # value = join(", ", var.string_list)
  # value = contains(var.string_list, "srv2")
  value = toset(var.string_list)
}


