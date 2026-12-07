output "vpc" {
  value = module.vpn.vpc_id
}

output "public_subnet" {
  value = module.vpn.public_subnets
}

output "private_subnet" {
  value = module.vpn.private_subnets
}
