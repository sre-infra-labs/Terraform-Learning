# STEP 6b - inputs of pg-nlb

variable "name" {
  description = "Short name, e.g. docpg-cls1-writer (NLB names max 32 chars)"
  type        = string
}

variable "vpc_id" {
  type = string
}

variable "subnet_ids" {
  description = "Private subnet ids for the NLB (one per AZ)"
  type        = list(string)
}

variable "target_instance_ids" {
  description = "Instance ids of the DB nodes behind the writer endpoint"
  type        = list(string)
}

variable "db_port" {
  type    = number
  default = 5432
}

variable "health_port" {
  description = "Patroni REST port used for the /primary health check"
  type        = number
  default     = 8008
}
