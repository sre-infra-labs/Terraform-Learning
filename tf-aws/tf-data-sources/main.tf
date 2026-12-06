terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
  backend "s3" {
    bucket = "backups--ajaydwivedi"
    key = "tf-backups/aws-data-sources.tfstate"
    region = "ap-south-1"
    use_lockfile = true
    encrypt = true
  }
}

provider "aws" {
  region = "ap-south-1"
}

data "aws_ami" "my_ec2_ami" {
  # most_recent = true
  # owners = ["amazon"]

  # filter {
  #   name = "description"
  #   values = ["Amazon Linux 2023 AMI * x86_64 HVM kernel-6.18"]
  # }

  filter {
    name = "image-id"
    values = ["ami-0593d733c2fc5bd2e"]
  }

  # filter {
  #   name = "architecture"
  #   values = ["x86_64"]
  # }

  # filter {
  #   name   = "root-device-type"
  #   values = ["ebs"]
  # }
}

data "aws_vpc" "my_vpc" {
  tags = {
    Name = "my-vpc"
  }
}

data "aws_subnet" "private_subnet" {
  tags = {
    Name = "private-subnet-az1"
  }
}

data "aws_security_group" "web_server" {
  vpc_id = data.aws_vpc.my_vpc.id

  tags = {
    Name = "WebServer"
  }
}
output "sg-web_server" {
  value = data.aws_security_group.web_server
}

# To get the account details
data "aws_caller_identity" "current" {
}
output "caller_info" {
  value = data.aws_caller_identity.current
}

data "aws_region" "current" {
}
output "region_name" {
  value = data.aws_region.current.region
}

# Get available availability zones
data "aws_availability_zones" "zones" {
  state = "available"
}
output "aws_zones" {
  value = data.aws_availability_zones.zones
}


# Create ec2 instance
resource "aws_instance" "myserver" {
  ami = data.aws_ami.my_ec2_ami.id
  instance_type = "t2.micro"
  key_name = "mumbai-key"
  subnet_id = data.aws_subnet.private_subnet.id

  vpc_security_group_ids = [data.aws_security_group.web_server.id]

  tags = {
    Name = "SampleServer"
    Env = "Dev"
  }
}

# Create security group
resource "aws_security_group" "new_sg" {
  vpc_id = data.aws_vpc.my_vpc.id
  description = "Associated with ec2 instance ${aws_instance.myserver.id}"

  #Outbound rule
  egress {
    from_port = 0
    to_port = 0
    protocol = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# Attach the new Security Group to the EC2's primary network interface
resource "aws_network_interface_sg_attachment" "sg_attachment" {
  security_group_id    = aws_security_group.new_sg.id
  network_interface_id = aws_instance.myserver.primary_network_interface_id
}


