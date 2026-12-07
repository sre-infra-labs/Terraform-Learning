# Root configuration for the prod environment.
# Has its own state (see backend.s3.tfbackend) and its own provider settings.
# The application code lives in ../../modules/app and is shared with other envs.

terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }

  # Settings are supplied at init time:
  #   terraform init -backend-config=backend.s3.tfbackend
  backend "s3" {}
}

variable "region" {
  description = "AWS region for the prod environment."
  type        = string
  default     = "ap-south-1"
}

variable "aws_profile" {
  description = "AWS CLI profile for this environment. null uses the default credential chain."
  type        = string
  default     = null
}

provider "aws" {
  region  = var.region
  profile = var.aws_profile
}

module "app" {
  source = "../../modules/app"

  name = "tfdemo-app"
  env  = "prod"
  tags = { Criticality = "high" }
}
