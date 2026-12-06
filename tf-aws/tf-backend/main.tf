terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
  backend "s3" {
    bucket = "backups--ajaydwivedi"
    key = "tf-backups/backend.tfstate"
    region = "ap-south-1"
    use_lockfile = true
    encrypt = true
  }
}

# Configure the AWS Provider
provider "aws" {
  region = "ap-south-1"
}

# Look up the existing security groups in the default VPC
data "aws_vpc" "default" {
  default = true
}

data "aws_security_group" "webserver" {
  vpc_id = data.aws_vpc.default.id

  filter {
    name   = "group-name"
    values = ["WebServer"]
  }
}

data "aws_security_group" "default" {
  vpc_id = data.aws_vpc.default.id

  filter {
    name   = "group-name"
    values = ["default"]
  }
}

# Create an EC2 instance
resource "aws_instance" "my-web-server" {
  ami           = "ami-0593d733c2fc5bd2e" # Amazon Linux 2 AMI
  instance_type = "t2.micro"
  key_name      = "mumbai-key"

  vpc_security_group_ids = [
    data.aws_security_group.webserver.id,
    data.aws_security_group.default.id,
  ]

  tags = {
    Name = "my-web-server"
    Owner = "ajay.dwivedi2007@gmail.com"
  }
}
