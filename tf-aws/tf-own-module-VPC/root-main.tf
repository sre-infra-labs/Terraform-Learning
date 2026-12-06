terraform {
  backend "s3" {
    bucket = "backups--ajaydwivedi"
    key = "tf-backups/tf-own-module-VPC.tfstate"
    region = "ap-south-1"
    use_lockfile = true
    encrypt = true
  }
}

provider "aws" {
  region = "ap-south-1"
}

module "vpn" {
  source = "./module/vpc"

  vpc_config = {
    cidr_block = "10.0.0.0/16"
    name = "my-test-vpc"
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



