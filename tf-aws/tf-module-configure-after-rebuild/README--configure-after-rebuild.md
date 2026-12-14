# Configre AWS/Floci for Usage

Create required objects like -

- vpc
- subnets (public + private)
- s3 bucket

## To deplay on AWS

```bash
cd /stale-storage/GitHub/Terraform-Learning/tf-aws/tf-module-iam-group-users

ln -f -s provider.tf.aws provider.tf

# work in [aws] workspace
terraform workspace show
terraform workspace list
terraform workspace new aws
terraform workspace select aws

```

## To deploy on Floci (local AWS Emulator)

```bash
cd /stale-storage/GitHub/Terraform-Learning/tf-aws/tf-module-iam-group-users
ln -f -s provider.tf.floci provider.tf

# work in [floci] workspace
terraform workspace show
terraform workspace list
terraform workspace new floci
terraform workspace select floci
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

