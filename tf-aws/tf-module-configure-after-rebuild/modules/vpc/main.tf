
resource "aws_vpc" "main" {
  cidr_block = var.vpc_config.cidr_block

  tags = {
    Name = var.vpc_config.name
  }
}

resource "aws_subnet" "main" {
  vpc_id = aws_vpc.main.id

  for_each = var.subnet_config #key={cidr, az}

  cidr_block = each.value.cidr_block
  availability_zone = each.value.az

  tags = {
    Name = each.key
  }
}

locals {
  public_subnet = {
    # key={} if public is true in subnet_config
    for key, config in var.subnet_config: key => config if config.public
  }

  private_subnet = {
    # key={} if public is true in subnet_config
    for key, config in var.subnet_config: key => config if !config.public
  }
}

# Internet Gateway, if there is atleast one public subnet
resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id
  count = length(local.public_subnet) > 0 ? 1 : 0

  tags = {
    Name = "igw--${aws_vpc.main.id}"
  }
}

# Routing table
resource "aws_route_table" "main" {
  count = length(local.public_subnet) > 0 ? 1 : 0
  vpc_id = aws_vpc.main.id
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main[0].id
  }
}

# Attach internet gateway to public subnet
resource "aws_route_table_association" "main" {
  #count = length(local.public_subnet)
  for_each = local.public_subnet # public_subnet={} private

  subnet_id = aws_subnet.main[each.key].id
  route_table_id = aws_route_table.main[0].id
}

# create security group for "WebServer"
resource "aws_security_group" "webserver" {
  vpc_id = aws_vpc.main.id
  name = "webserver"
  description = "Allow inbound HTTP(s) traffic"

  # Inbound HTTP (Port 80)
  ingress {
    from_port = 80
    to_port = 80
    protocol = "tcp"
    cidr_blocks = [var.vpc_config.cidr_block]
  }

  # Inbound HTTP (Port 443)
  ingress {
    from_port = 443
    to_port = 443
    protocol = "tcp"
    cidr_blocks = [var.vpc_config.cidr_block]
  }

  # Inbound HTTP (Port 8080)
  ingress {
    from_port = 8080
    to_port = 8080
    protocol = "tcp"
    cidr_blocks = [var.vpc_config.cidr_block]
  }

  tags = {
    Name = "webserver"
  }
}

# create security group for "SSH"
resource "aws_security_group" "ssh" {
  vpc_id = aws_vpc.main.id
  name = "ssh"
  description = "Allow inbound SSH traffic"

  # Inbound SSH (Port 22)
  ingress {
    from_port = 22
    to_port = 22
    protocol = "tcp"
    cidr_blocks = [var.vpc_config.cidr_block]
  }

  # Inbound node_exporter (Port 9100)
  ingress {
    from_port = 9100
    to_port = 9100
    protocol = "tcp"
    cidr_blocks = [var.vpc_config.cidr_block]
  }

  # Inbound Rule: All ICMP IPv4)
  ingress {
    cidr_blocks = [var.vpc_config.cidr_block]
    from_port = -1
    protocol = "icmp"
    to_port = -1
  }

  #Outbound rule
  egress {
    from_port = 0
    to_port = 0
    protocol = "-1"
    cidr_blocks = [var.vpc_config.cidr_block]
  }

  tags = {
    Name = "ssh"
  }
}

# create security group for "postgres"
resource "aws_security_group" "postgres" {
  vpc_id = aws_vpc.main.id
  name = "postgres"
  description = "Allow inbound PostgreSQL traffic (tcp/5432)"

  # Inbound postgres (Port 5432)
  ingress {
    from_port = 5432
    to_port = 5432
    protocol = "tcp"
    cidr_blocks = [var.vpc_config.cidr_block]
  }

  # Inbound pgexporter (Port 9187)
  ingress {
    from_port = 9187
    to_port = 9187
    protocol = "tcp"
    cidr_blocks = [var.vpc_config.cidr_block]
  }

  tags = {
    Name = "postgres"
  }
}

# create security group for "sqlserver"
resource "aws_security_group" "sqlserver" {
  vpc_id = aws_vpc.main.id
  name = "sqlserver"
  description = "Allow inbound SQLServer traffic (tcp/1433)"

  # Inbound sqlserver (Port 1433)
  ingress {
    from_port = 1433
    to_port = 1433
    protocol = "tcp"
    cidr_blocks = [var.vpc_config.cidr_block]
  }

  # Inbound win_exporter (Port 9182)
  ingress {
    from_port = 9182
    to_port = 9182
    protocol = "tcp"
    cidr_blocks = [var.vpc_config.cidr_block]
  }

  # Inbound sql_exporter (Port 9399)
  ingress {
    from_port = 9399
    to_port = 9399
    protocol = "tcp"
    cidr_blocks = [var.vpc_config.cidr_block]
  }

  tags = {
    Name = "sqlserver"
  }
}

# create security group for "cockpit"/"prometheus"
resource "aws_security_group" "cockpit" {
  vpc_id = aws_vpc.main.id
  name = "cockpit"
  description = "Allow inbound Cockit/Prometheus traffic (tcp/9090)"

  # Inbound postgres (Port 5432)
  ingress {
    from_port = 9090
    to_port = 9090
    protocol = "tcp"
    cidr_blocks = [var.vpc_config.cidr_block]
  }

  tags = {
    Name = "cockpit"
  }
}


