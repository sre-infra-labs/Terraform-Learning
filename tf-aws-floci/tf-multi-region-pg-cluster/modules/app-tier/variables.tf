# STEP 7b - inputs of app-tier (primary region only)

variable "name" {
  description = "Prefix for names, e.g. docpg-cls1-app"
  type        = string
}

variable "vpc_id" {
  type = string
}

variable "vpc_cidr" {
  type = string
}

variable "azs" {
  type = list(string)
}

variable "public_subnet_ids" {
  type = list(string)
}

variable "private_subnet_ids" {
  type = list(string)
}

variable "app_nodes" {
  description = "Two app nodes in the list, in different AZs (as in the primary cluster)"
  type = list(object({
    name = string
    az   = string
  }))
}

variable "instance_type" {
  type = string
}

variable "app_port" {
  type    = number
  default = 3000
}

variable "alb_allowed_cidr" {
  description = "Who may reach the ALB on port 80 (your laptop /32, or 0.0.0.0/0 for a public demo)"
  type        = string
}

variable "db_host" {
  description = "DB host the app connects to: the writer NLB DNS name (the VIP)"
  type        = string
}

variable "db_port" {
  type    = number
  default = 5432
}

variable "db_name" {
  type = string
}

variable "db_user" {
  type = string
}

variable "db_password" {
  type      = string
  sensitive = true
}
