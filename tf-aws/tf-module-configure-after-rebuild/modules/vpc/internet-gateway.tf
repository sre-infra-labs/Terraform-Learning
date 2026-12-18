# Internet Gateway, if there is at least one public subnet
resource "aws_internet_gateway" "main" {
  count = length(local.public_subnet) > 0 ? 1 : 0

  vpc_id = aws_vpc.main.id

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
  for_each = local.public_subnet_ids

  subnet_id = each.value
  route_table_id = aws_route_table.main[0].id
}

