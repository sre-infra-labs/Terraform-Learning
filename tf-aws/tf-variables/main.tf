terraform {
  required_providers {
    aws = {
      source = "hashicorp/aws"
      version = "~>6.75.0"
    }
  }
  backend "s3" {
    bucket = "backups--ajaydwivedi"
    key = "tf-backups/tf-variables.tfstate"
    region = "ap-south-1"
    use_lockfile = true
    encrypt = true
  }
}

provider "aws" {
  region = "ap-south-1"
}

locals {
  Name = "SampleServer"

  CommonTags = {
    Instance = local.Name
    Owner = "ajay.dwivedi2007@gmail.com"
  }
}

resource "aws_instance" "myserver" {
  ami = "ami-0593d733c2fc5bd2e"
  instance_type = var.instance_type

  root_block_device {
    delete_on_termination = true
    volume_size = var.root_volume_config.v_size
    volume_type = var.root_volume_config.v_type
  }

  tags = merge(var.additional_tags, local.CommonTags, {
    Name = local.Name
  })
}


