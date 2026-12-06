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
    key = "tf-backups/tf-multi-resources.tfstate"
    region = "ap-south-1"
    use_lockfile = true
    encrypt = true
  }
}

provider "aws" {
  region = "ap-south-1"
}

locals {
  project = "project-01"
}

resource "aws_vpc" "my_vpc" {
  cidr_block = "10.1.0.0/16"

  tags = {
    Name = "${local.project}-vpc"
  }
}

resource "aws_subnet" "main" {
  vpc_id = aws_vpc.my_vpc.id
  availability_zone = "ap-south-1a"
  cidr_block = "10.1.${count.index+1}.0/24"
  count = 2

  tags = {
    Name = "${local.project}-subnet-${count.index+1}"
  }
}

# # Creating multiple ec2 instances with different ami & instance type using "count"
# resource "aws_instance" "main" {
#   count = length(var.ec2_config)

#   ami = var.ec2_config[count.index].ami
#   instance_type = var.ec2_config[count.index].instance_type

#   subnet_id = element(aws_subnet.main[*].id, count.index % length(aws_subnet.main))

#   key_name = "mumbai-key"
#   root_block_device {
#     delete_on_termination = true
#     volume_size = 8
#     volume_type = "gp2"
#   }

#   tags = {
#     Name = "${local.project}-instance-${count.index+1}"
#   }

# }

# Creating multiple ec2 instances with different ami & instance type using "for_each"
resource "aws_instance" "main" {
  for_each = var.ec2_map # we get each.key and each.value

  ami = each.value.ami
  instance_type = each.value.instance_type

  subnet_id = element(aws_subnet.main[*].id, index(keys(var.ec2_map), each.key) % length(aws_subnet.main))

  tags = {
    Name = "${local.project}-instance-${each.key}"
  }

  key_name = "mumbai-key"
  root_block_device {
    delete_on_termination = true
    volume_size = 8
    volume_type = "gp2"
  }
}

output "aws_subnet_id" {
  value = aws_subnet.main[0].id
}


