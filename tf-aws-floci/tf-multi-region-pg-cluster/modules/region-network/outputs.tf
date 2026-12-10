# STEP 3 - what the rest of the project needs from the network

output "vpc_id" {
  # TODO: aws_vpc.this.id
  value = null
}

output "vpc_cidr" {
  # TODO: aws_vpc.this.cidr_block
  value = null
}

output "azs" {
  # TODO: var.azs
  value = null
}

output "public_subnet_ids" {
  # TODO: aws_subnet.public[*].id
  value = null
}

output "private_subnet_ids" {
  # TODO: aws_subnet.private[*].id
  value = null
}

output "private_subnet_cidrs" {
  # TODO: aws_subnet.private[*].cidr_block
  value = null
}

output "private_route_table_id" {
  # TODO: aws_route_table.private.id  (peering adds the peer route here)
  value = null
}
