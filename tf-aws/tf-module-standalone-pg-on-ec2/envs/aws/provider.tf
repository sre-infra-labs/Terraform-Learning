terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "3.9.1"
    }
  }

  backend "s3" {
    bucket = "backups--ajaydwivedi"
    key = "tf-backups/tf-module-standalone-pg-on-ec2-aws.tfstate"
    region = "ap-south-1"
    use_lockfile = true
    encrypt = true
  }
}

provider "aws" {
  region     = "ap-south-1"

  default_tags {
    tags = {
      Owner = var.owner_email
    }
  }
}

