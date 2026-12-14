This is complete config to work with this module.

USAGE
```
provider "aws" {
  region = "ap-south-1"
}

module "vpn" {
  source = "./module/vpc"

  vpc_config = {
    cidr_block = "10.0.0.0/16"
    name = "your_vpc_name"
  }

  subnet_config = {
    private-subnet = {
      cidr_block = "10.0.1.0/24"
      az = "ap-south-1a"
    }

    public-subnet = {
      cidr_block = "10.0.101.0/24"
      az = "ap-south-1a"
      # To set the subnet as public, defaults is private
      public = true
    }
  }
}
```
