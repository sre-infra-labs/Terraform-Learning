locals {
  sg_cidr_blocks_vpc = [var.vpc_config.cidr_block]
}


# create security group for HTTP(s) & tcp/8080
resource "aws_security_group" "webserver-vpc" {
  vpc_id = aws_vpc.main.id
  name = "webserver-vpc"
  description = "Allow inbound HTTP(s) traffic for vpc network"

  # Inbound HTTP (Port 80)
  ingress {
    from_port = 80
    to_port = 80
    protocol = "tcp"
    cidr_blocks = local.sg_cidr_blocks_vpc
  }

  # Inbound HTTP (Port 443)
  ingress {
    from_port = 443
    to_port = 443
    protocol = "tcp"
    cidr_blocks = local.sg_cidr_blocks_vpc
  }

  # Inbound HTTP (Port 8080)
  ingress {
    from_port = 8080
    to_port = 8080
    protocol = "tcp"
    cidr_blocks = local.sg_cidr_blocks_vpc
  }

  tags = {
    Name = "webserver-vpc"
  }
}

# create security group for SSH, node_exporter & ICMP
resource "aws_security_group" "ssh-vpc" {
  vpc_id = aws_vpc.main.id
  name = "ssh-vpc"
  description = "Allow inbound SSH traffic for vpc network"

  # Inbound SSH (Port 22)
  ingress {
    from_port = 22
    to_port = 22
    protocol = "tcp"
    cidr_blocks = local.sg_cidr_blocks_vpc
  }

  # Inbound node_exporter (Port 9100)
  ingress {
    from_port = 9100
    to_port = 9100
    protocol = "tcp"
    cidr_blocks = local.sg_cidr_blocks_vpc
  }

  # Inbound Rule: All ICMP IPv4)
  ingress {
    cidr_blocks = local.sg_cidr_blocks_vpc
    from_port = -1
    protocol = "icmp"
    to_port = -1
  }

  #Outbound rule
  egress {
    from_port = 0
    to_port = 0
    protocol = "-1"
    cidr_blocks = local.sg_cidr_blocks_vpc
  }

  tags = {
    Name = "ssh-vpc"
  }
}

# create security group for PostgreSQL & pgexporter
resource "aws_security_group" "postgres-vpc" {
  vpc_id = aws_vpc.main.id
  name = "postgres-vpc"
  description = "Allow inbound PostgreSQL traffic (tcp/5432) for vpc network"

  # Inbound postgres (Port 5432)
  ingress {
    from_port = 5432
    to_port = 5432
    protocol = "tcp"
    cidr_blocks = local.sg_cidr_blocks_vpc
  }

  # Inbound pgexporter (Port 9187)
  ingress {
    from_port = 9187
    to_port = 9187
    protocol = "tcp"
    cidr_blocks = local.sg_cidr_blocks_vpc
  }

  tags = {
    Name = "postgres-vpc"
  }
}

# create security group for SQLServer, win_exporter, sql_exporter
resource "aws_security_group" "sqlserver-vpc" {
  vpc_id = aws_vpc.main.id
  name = "sqlserver-vpc"
  description = "Allow inbound SQLServer traffic (tcp/1433) for vpc network"

  # Inbound sqlserver (Port 1433)
  ingress {
    from_port = 1433
    to_port = 1433
    protocol = "tcp"
    cidr_blocks = local.sg_cidr_blocks_vpc
  }

  # Inbound win_exporter (Port 9182)
  ingress {
    from_port = 9182
    to_port = 9182
    protocol = "tcp"
    cidr_blocks = local.sg_cidr_blocks_vpc
  }

  # Inbound sql_exporter (Port 9399)
  ingress {
    from_port = 9399
    to_port = 9399
    protocol = "tcp"
    cidr_blocks = local.sg_cidr_blocks_vpc
  }

  tags = {
    Name = "sqlserver-vpc"
  }
}

# create security group for "cockpit"/"prometheus"
resource "aws_security_group" "cockpit-vpc" {
  vpc_id = aws_vpc.main.id
  name = "cockpit-vpc"
  description = "Allow inbound Cockit/Prometheus traffic (tcp/9090) for vpc network"

  # Inbound postgres-vpc (Port 5432)
  ingress {
    from_port = 9090
    to_port = 9090
    protocol = "tcp"
    cidr_blocks = local.sg_cidr_blocks_vpc
  }

  tags = {
    Name = "cockpit-vpc"
  }
}
