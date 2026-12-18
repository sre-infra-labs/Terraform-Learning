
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
