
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
  availability_zone = "${var.region}a"
  tags = {
    Name = "private-subnet-az1"
  }
}

resource "aws_subnet" "private-subnet-az2" {
  vpc_id = aws_vpc.my-vpc.id
  cidr_block = "10.0.2.0/24"
  availability_zone = "${var.region}b"
  tags = {
    Name = "private-subnet-az2"
  }
}

resource "aws_subnet" "private-subnet-az3" {
  vpc_id = aws_vpc.my-vpc.id
  cidr_block = "10.0.3.0/24"
  availability_zone = "${var.region}c"
  tags = {
    Name = "private-subnet-az3"
  }
}

resource "aws_subnet" "public-subnet-az1" {
  vpc_id = aws_vpc.my-vpc.id
  cidr_block = "10.0.11.0/24"
  availability_zone = "${var.region}a"
  tags = {
    Name = "public-subnet-az1"
  }
}

resource "aws_subnet" "public-subnet-az2" {
  vpc_id = aws_vpc.my-vpc.id
  cidr_block = "10.0.12.0/24"
  availability_zone = "${var.region}b"
  tags = {
    Name = "public-subnet-az2"
  }
}

resource "aws_subnet" "public-subnet-az3" {
  vpc_id = aws_vpc.my-vpc.id
  cidr_block = "10.0.13.0/24"
  availability_zone = "${var.region}c"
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

