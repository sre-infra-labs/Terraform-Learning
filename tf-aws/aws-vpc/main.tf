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
    key = "tf-backups/aws-vpc.tfstate"
    region = "ap-south-1"
    use_lockfile = true
    encrypt = true
  }
}

resource "random_id" "rand_id" {
  byte_length = 8
}

# Configure the AWS Provider
provider "aws" {
  region = "ap-south-1"
}

# create a vpc
resource "aws_vpc" "my-vpc" {
  cidr_block = "10.0.0.0/16"
  tags = {
    Name = "my-vpc"
    Purpose = "Terraform Learning"
  }
}

# create subnets
resource "aws_subnet" "private-subnet-az1" {
  vpc_id = aws_vpc.my-vpc.id
  cidr_block = "10.0.1.0/24"
  availability_zone = "ap-south-1a"
  tags = {
    Name = "private-subnet-az1"
  }
}

resource "aws_subnet" "private-subnet-az2" {
  vpc_id = aws_vpc.my-vpc.id
  cidr_block = "10.0.2.0/24"
  availability_zone = "ap-south-1b"
  tags = {
    Name = "private-subnet-az2"
  }
}

resource "aws_subnet" "private-subnet-az3" {
  vpc_id = aws_vpc.my-vpc.id
  cidr_block = "10.0.3.0/24"
  availability_zone = "ap-south-1c"
  tags = {
    Name = "private-subnet-az3"
  }
}

resource "aws_subnet" "public-subnet-az1" {
  vpc_id = aws_vpc.my-vpc.id
  cidr_block = "10.0.11.0/24"
  availability_zone = "ap-south-1a"
  tags = {
    Name = "public-subnet-az1"
  }
}

resource "aws_subnet" "public-subnet-az2" {
  vpc_id = aws_vpc.my-vpc.id
  cidr_block = "10.0.12.0/24"
  availability_zone = "ap-south-1b"
  tags = {
    Name = "public-subnet-az2"
  }
}

resource "aws_subnet" "public-subnet-az3" {
  vpc_id = aws_vpc.my-vpc.id
  cidr_block = "10.0.13.0/24"
  availability_zone = "ap-south-1c"
  tags = {
    Name = "public-subnet-az3"
  }
}

# Internet gateway
resource "aws_internet_gateway" "my-igw" {
  vpc_id = aws_vpc.my-vpc.id
  tags = {
    Name = "my-igw"
  }
}

# Routing table
resource "aws_route_table" "my-rt" {
  vpc_id = aws_vpc.my-vpc.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.my-igw.id
  }
}

resource "aws_route_table_association" "public-subnet-az1" {
  route_table_id = aws_route_table.my-rt.id
  subnet_id = aws_subnet.public-subnet-az1.id
}
resource "aws_route_table_association" "public-subnet-az2" {
  route_table_id = aws_route_table.my-rt.id
  subnet_id = aws_subnet.public-subnet-az2.id
}
resource "aws_route_table_association" "public-subnet-az3" {
  route_table_id = aws_route_table.my-rt.id
  subnet_id = aws_subnet.public-subnet-az3.id
}

# Create an EC2 instance
resource "aws_instance" "myserver" {
  ami           = "ami-0593d733c2fc5bd2e" # Amazon Linux 2 AMI
  instance_type = "t2.micro"
  key_name      = "mumbai-key"
  subnet_id = aws_subnet.public-subnet-az1.id

  tags = {
    Name = "SampleServer"
  }
}



