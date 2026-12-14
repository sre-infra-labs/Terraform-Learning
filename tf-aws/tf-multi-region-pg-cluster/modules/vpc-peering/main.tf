# STEP 4 - cross-region VPC peering between primary (requester) and DR (accepter).
# Two providers are required; the caller maps them in the module block.

terraform {
  required_providers {
    aws = {
      source                = "hashicorp/aws"
      version               = "~> 6.0"
      configuration_aliases = [aws.requester, aws.accepter]
    }
  }
}

# Requester side (primary region): creates the peering request
resource "aws_vpc_peering_connection" "this" {
  provider = aws.requester

  # TODO: vpc_id       = var.requester_vpc_id
  # TODO: peer_vpc_id  = var.accepter_vpc_id
  # TODO: peer_region  = var.accepter_region   (required for cross-region)
  # TODO: auto_accept  = false                 (cross-region cannot auto-accept)
  # TODO: tags
}

# Accepter side (DR region): accepts the request
resource "aws_vpc_peering_connection_accepter" "this" {
  provider = aws.accepter

  # TODO: vpc_peering_connection_id = aws_vpc_peering_connection.this.id
  # TODO: auto_accept  -> do NOT set for cross-region (only same-region/same-account)
  # TODO: tags
}

# Route: primary private route table -> DR VPC CIDR via peering
resource "aws_route" "requester_to_accepter" {
  provider = aws.requester

  # TODO: route_table_id            = var.requester_route_table_id
  # TODO: destination_cidr_block    = var.accepter_cidr
  # TODO: vpc_peering_connection_id = aws_vpc_peering_connection.this.id
  # TODO: depends_on = [aws_vpc_peering_connection_accepter.this]
}

# Route: DR private route table -> primary VPC CIDR via peering
resource "aws_route" "accepter_to_requester" {
  provider = aws.accepter

  # TODO: route_table_id            = var.accepter_route_table_id
  # TODO: destination_cidr_block    = var.requester_cidr
  # TODO: vpc_peering_connection_id = aws_vpc_peering_connection.this.id
  # TODO: depends_on = [aws_vpc_peering_connection_accepter.this]
}
