# STEP 3 - one region's network: VPC, 3 public + 3 private subnets, IGW, NAT, route tables,
# EC2 Instance Connect endpoint (SSH to private nodes without a public IP).
# Provider is passed in by the caller (aws.primary or aws.dr). Do not declare a provider here.
#
# Who lives where:
#   public subnets  : ALB, NAT gateway, app-node public ENI (internet egress / ingress from ALB)
#   private subnets : DB nodes, internal NLB (DB "VIP"), app-node private ENI
#   DB nodes have NO public IP. Outbound (apt, pgbackrest, SSM agent) goes through the NAT gateway.

terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

# VPC
resource "aws_vpc" "this" {
  # TODO: cidr_block = var.vpc_cidr, enable_dns_support = true, enable_dns_hostnames = true
  # TODO: tags = { Name = var.name }
}

# Public subnets (3, one per AZ)
resource "aws_subnet" "public" {
  count = 3 # TODO: use length(var.azs)

  # TODO: vpc_id
  # TODO: cidr_block               = cidrsubnet(var.vpc_cidr, 8, count.index)        -> 10.x.0.0/24, 10.x.1.0/24, 10.x.2.0/24
  # TODO: availability_zone        = var.azs[count.index]
  # TODO: map_public_ip_on_launch  = false   (public IPs are given per ENI, not per subnet)
  # TODO: tags
}

# Private subnets (3, one per AZ)
resource "aws_subnet" "private" {
  count = 3 # TODO: use length(var.azs)

  # TODO: vpc_id
  # TODO: cidr_block        = cidrsubnet(var.vpc_cidr, 8, count.index + 10)  -> 10.x.10.0/24, ...
  # TODO: availability_zone = var.azs[count.index]
  # TODO: tags
}

# Internet gateway (public subnets only)
resource "aws_internet_gateway" "this" {
  # TODO: vpc_id, tags
}

# Public route table: 0.0.0.0/0 -> IGW, associated with the 3 public subnets
resource "aws_route_table" "public" {
  # TODO: vpc_id, tags
}

resource "aws_route" "public_default" {
  # TODO: route_table_id, destination_cidr_block = "0.0.0.0/0", gateway_id = IGW
}

resource "aws_route_table_association" "public" {
  count = 3 # TODO: length(var.azs)

  # TODO: subnet_id = aws_subnet.public[count.index].id
  # TODO: route_table_id = aws_route_table.public.id
}

# NAT gateway: gives private subnets outbound internet (package install, S3, SSM agent)
# without any public IP on DB nodes. One NAT is enough for the lab (single-AZ dependency).
resource "aws_eip" "nat" {
  # TODO: domain = "vpc", tags
}

resource "aws_nat_gateway" "this" {
  # TODO: allocation_id = aws_eip.nat.id
  # TODO: subnet_id     = aws_subnet.public[0].id     <- NAT lives in a PUBLIC subnet
  # TODO: depends_on = [aws_internet_gateway.this]
  # TODO: tags
}

# Private route table: default route -> NAT. The peering module adds the peer VPC CIDR route here too.
resource "aws_route_table" "private" {
  # TODO: vpc_id, tags
}

resource "aws_route" "private_default" {
  # TODO: route_table_id = aws_route_table.private.id
  # TODO: destination_cidr_block = "0.0.0.0/0"
  # TODO: nat_gateway_id = aws_nat_gateway.this.id
}

resource "aws_route_table_association" "private" {
  count = 3 # TODO: length(var.azs)

  # TODO: subnet_id = aws_subnet.private[count.index].id
  # TODO: route_table_id = aws_route_table.private.id
}

# OPTIONAL: S3 gateway endpoint on the private route table so pgbackrest uses S3 without NAT.
# resource "aws_vpc_endpoint" "s3" {
#   # TODO: vpc_id, service_name = "com.amazonaws.<region>.s3", vpc_endpoint_type = "Gateway"
#   # TODO: route_table_ids = [aws_route_table.private.id]
# }

# Security group for the EC2 Instance Connect endpoint: may open port 22 to the VPC only
resource "aws_security_group" "eic" {
  # TODO: name, description, vpc_id = aws_vpc.this.id
  # TODO: egress 22/tcp to var.vpc_cidr
  # TODO: tags
}

# EC2 Instance Connect endpoint (in a private subnet): laptop -> private node on port 22, no public IP
resource "aws_ec2_instance_connect_endpoint" "this" {
  # TODO: subnet_id = aws_subnet.private[0].id
  # TODO: security_group_ids = [aws_security_group.eic.id]
  # TODO: tags
}
