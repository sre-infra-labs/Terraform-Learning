data "aws_caller_identity" "current" {}

locals {
  account_id = data.aws_caller_identity.current.account_id
  is_emulator_active = local.account_id == "000000000000" ? true : false
}

module "vpc" {
  source = "../../modules/vpc"

  vpc_config = {
    cidr_block = "10.0.0.0/16"
    name = "my-vpc"
  }

  subnet_config = {
    private-subnet-az1 = {
      cidr_block = "10.0.1.0/24"
      az = "ap-south-1a"
    }
    private-subnet-az2 = {
      cidr_block = "10.0.2.0/24"
      az = "ap-south-1b"
    }
    private-subnet-az3 = {
      cidr_block = "10.0.3.0/24"
      az = "ap-south-1c"
    }

    public-subnet-az1 = {
      cidr_block = "10.0.101.0/24"
      az = "ap-south-1a"
      public = true
    }
    public-subnet-az2 = {
      cidr_block = "10.0.102.0/24"
      az = "ap-south-1b"
      public = true
    }
    public-subnet-az3 = {
      cidr_block = "10.0.103.0/24"
      az = "ap-south-1c"
      public = true
    }
  }
}

