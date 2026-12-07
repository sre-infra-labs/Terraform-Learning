variable "name" {
  description = "Base name for the application resources."
  type        = string
}

variable "env" {
  description = "Environment name, e.g. dev or prod."
  type        = string
}

variable "tags" {
  description = "Extra tags merged onto every resource."
  type        = map(string)
  default     = {}
}
