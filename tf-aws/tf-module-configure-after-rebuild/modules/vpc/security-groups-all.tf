locals {
  sg_cidr_blocks_all = ["0.0.0.0/0"]
}


# create security group for HTTP(s) & tcp/8080
resource "aws_security_group" "webserver-all" {
  vpc_id = aws_vpc.main.id
  name = "webserver-all"
  description = "Allow inbound HTTP(s) traffic for anywhere"

  # Inbound HTTP (Port 80)
  ingress {
    from_port = 80
    to_port = 80
    protocol = "tcp"
    cidr_blocks = local.sg_cidr_blocks_all
  }

  # Inbound HTTP (Port 443)
  ingress {
    from_port = 443
    to_port = 443
    protocol = "tcp"
    cidr_blocks = local.sg_cidr_blocks_all
  }

  # Inbound HTTP (Port 8080)
  ingress {
    from_port = 8080
    to_port = 8080
    protocol = "tcp"
    cidr_blocks = local.sg_cidr_blocks_all
  }

  tags = {
    Name = "webserver-all"
  }
}

# create security group for SSH, node_exporter & ICMP
resource "aws_security_group" "ssh-all" {
  vpc_id = aws_vpc.main.id
  name = "ssh-all"
  description = "Allow inbound SSH traffic for anywhere"

  # Inbound SSH (Port 22)
  ingress {
    from_port = 22
    to_port = 22
    protocol = "tcp"
    cidr_blocks = local.sg_cidr_blocks_all
  }

  # Inbound node_exporter (Port 9100)
  ingress {
    from_port = 9100
    to_port = 9100
    protocol = "tcp"
    cidr_blocks = local.sg_cidr_blocks_all
  }

  # Inbound Rule: All ICMP IPv4)
  ingress {
    cidr_blocks = local.sg_cidr_blocks_all
    from_port = -1
    protocol = "icmp"
    to_port = -1
  }

  #Outbound rule
  egress {
    from_port = 0
    to_port = 0
    protocol = "-1"
    cidr_blocks = local.sg_cidr_blocks_all
  }

  tags = {
    Name = "ssh-all"
  }
}

# create security group for PostgreSQL & pgexporter
resource "aws_security_group" "postgres-all" {
  vpc_id = aws_vpc.main.id
  name = "postgres-all"
  description = "Allow inbound PostgreSQL traffic (tcp/5432) for anywhere"

  # Inbound postgres (Port 5432)
  ingress {
    from_port = 5432
    to_port = 5432
    protocol = "tcp"
    cidr_blocks = local.sg_cidr_blocks_all
  }

  # Inbound pgexporter (Port 9187)
  ingress {
    from_port = 9187
    to_port = 9187
    protocol = "tcp"
    cidr_blocks = local.sg_cidr_blocks_all
  }

  tags = {
    Name = "postgres-all"
  }
}

# create security group for SQLServer, win_exporter, sql_exporter
resource "aws_security_group" "sqlserver-all" {
  vpc_id = aws_vpc.main.id
  name = "sqlserver-all"
  description = "Allow inbound SQLServer traffic (tcp/1433) for anywhere"

  # Inbound sqlserver (Port 1433)
  ingress {
    from_port = 1433
    to_port = 1433
    protocol = "tcp"
    cidr_blocks = local.sg_cidr_blocks_all
  }

  # Inbound win_exporter (Port 9182)
  ingress {
    from_port = 9182
    to_port = 9182
    protocol = "tcp"
    cidr_blocks = local.sg_cidr_blocks_all
  }

  # Inbound sql_exporter (Port 9399)
  ingress {
    from_port = 9399
    to_port = 9399
    protocol = "tcp"
    cidr_blocks = local.sg_cidr_blocks_all
  }

  tags = {
    Name = "sqlserver-all"
  }
}

# create security group for "cockpit"/"prometheus"
resource "aws_security_group" "cockpit-all" {
  vpc_id = aws_vpc.main.id
  name = "cockpit-all"
  description = "Allow inbound Cockit/Prometheus traffic (tcp/9090) for anywhere"

  # Inbound postgres-all (Port 5432)
  ingress {
    from_port = 9090
    to_port = 9090
    protocol = "tcp"
    cidr_blocks = local.sg_cidr_blocks_all
  }

  tags = {
    Name = "cockpit-all"
  }
}

