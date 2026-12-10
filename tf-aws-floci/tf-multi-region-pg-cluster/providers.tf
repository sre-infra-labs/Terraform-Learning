# STEP 2 - provider versions and the two regional providers

terraform {
  required_version = ">= 1.10.0" # use_lockfile needs 1.10+

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

# Primary region (ap-south-1)
provider "aws" {
  alias  = "primary"
  region = var.primary_region

  # TODO: access_key = "test", secret_key = "test"
  # TODO: skip_credentials_validation, skip_metadata_api_check,
  #       skip_requesting_account_id, s3_use_path_style = true
  # TODO: endpoints { ... } for every service this project uses
  #       (ec2, iam, sts, s3, ssm, ...) -> var.floci_endpoint
}

# DR region (ap-south-2) - same settings as primary, different alias/region
provider "aws" {
  alias  = "dr"
  region = var.dr_region

  # TODO: same arguments as the primary provider
}
