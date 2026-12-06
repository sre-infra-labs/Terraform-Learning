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
    key = "tf-backups/aws-vpc-ec2-nginx.tfstate"
    region = "ap-south-1"
    use_lockfile = true
    encrypt = true
  }
}


