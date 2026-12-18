
resource "aws_vpc" "main" {
  cidr_block = var.vpc_config.cidr_block

  # Required for RDS publicly_accessible = true (DNS hostnames default to false on custom VPCs)
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = var.vpc_config.name
  }
}

locals {
  private_subnet = {
    # key={} if public is true in subnet_config
    for key, config in var.subnet_config: key => config if !config.public
  }

  public_subnet = {
    # key={} if public is true in subnet_config
    for key, config in var.subnet_config: key => config if config.public
  }
}

resource "aws_subnet" "private" {
  vpc_id = aws_vpc.main.id

  for_each = local.private_subnet #key={cidr, az}

  cidr_block = each.value.cidr_block
  availability_zone = each.value.az

  tags = {
    Name = each.key
  }
}

resource "aws_subnet" "public" {
  vpc_id = aws_vpc.main.id

  for_each = local.public_subnet #key={cidr, az}

  cidr_block = each.value.cidr_block
  availability_zone = each.value.az

  tags = {
    Name = each.key
  }
}

locals {
  private_subnet_ids = [for subnet,config in aws_subnet.private: config.id]
  public_subnet_ids = [for subnet,config in aws_subnet.public: config.id]
}

output "public_subnet_ids" {
  value = local.public_subnet_ids
}

resource "aws_db_subnet_group" "private" {
  count = length(local.private_subnet) > 0 ? 1 : 0

  name        = "private-subnets"
  description = "Private subnets for multi az setup"
  subnet_ids  = local.private_subnet_ids

  tags = {
    Name = "private-subnets"
  }
}

resource "aws_db_subnet_group" "public" {
  count = length(local.public_subnet) > 0 ? 1 : 0

  name        = "public-subnets"
  description = "Public subnets for multi az setup"
  subnet_ids  = local.public_subnet_ids

  tags = {
    Name = "public-subnets"
  }
}


