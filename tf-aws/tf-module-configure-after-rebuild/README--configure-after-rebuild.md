# Configre AWS/Floci for Usage

Create required objects like -

- vpc
- subnets (public + private)
- security groups in vpc
- s3 bucket & prefixes
- db subnet groups

## To deploy terraform IAC

```bash
cd /stale-storage/GitHub/Terraform-Learning/tf-aws/tf-module-configure-after-rebuild/

# go to specific directory
cd ./envs/floci/ # for floci
# or
cd ./envs/aws/ # for aws

terraform plan
terraform apply

# to replace only a particular state
cd ./envs/floci/ # for floci
terraform state list
terraform apply -replace='terraform_data.ssh_key_floci[0]'
```

## Sample INPUT

```terraform
data "aws_caller_identity" "current" {}

module "vpc" {
  source = "./modules/vpc"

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

```

