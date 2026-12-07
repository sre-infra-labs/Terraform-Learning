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
  # backend "s3" {
  #   bucket = "backups--ajaydwivedi"
  #   key = "tf-backups/tf-resource-lifecycle.tfstate"
  #   region = "ap-south-1"
  #   use_lockfile = true
  #   encrypt = true
  # }
}

provider "aws" {
  region = "ap-south-1"
}

resource "aws_vpc" "main" {
  cidr_block = "10.1.0.0/16"
  tags = {
    Name = "my-vpc-validations"
  }
}

resource "aws_subnet" "private" {
  vpc_id = aws_vpc.main.id
  cidr_block = "10.1.1.0/24"
  tags = {
    Name = "subnet-in-${aws_vpc.main.id}"
  }
}

resource "aws_security_group" "main" {
  vpc_id = aws_vpc.main.id
  name = "my-sg"
  ingress {
    from_port = 80
    to_port = 80
    protocol = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_instance" "myserver" {
  ami           = "ami-0593d733c2fc5bd2e" # Amazon Linux 2 AMI
  instance_type = "t2.micro"
  key_name      = "mumbai-key"

  subnet_id = aws_subnet.private.id
  associate_public_ip_address = false

  vpc_security_group_ids = [aws_security_group.main.id]
  depends_on = [ aws_security_group.main ]

  lifecycle {
    # create_before_destroy = true
    # prevent_destroy = true
    # ignore_changes = [  ]
      # example, ignore_changes is used in tf-aws/aws-IAM-management/main.tf
    # replace_triggered_by = [ aws_security_group.main, aws_security_group.main.ingress ]

    precondition {
      condition = aws_security_group.main.id != ""
      error_message = "Security Group ID must not be blank"
    }

    # postcondition {
    #   condition = self.public_ip != ""
    #   error_message = "Public IP is not present"
    # }
  }
}

