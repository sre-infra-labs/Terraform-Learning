output "caller_identity" {
  value = {
    is_emulator_active = local.is_emulator_active
    account_id = data.aws_caller_identity.current.account_id
    arn        = data.aws_caller_identity.current.arn
    user_id    = data.aws_caller_identity.current.user_id
  }
}

output "vpc" {
  value = module.vpc.vpc_id
}

output "public_subnet" {
  value = module.vpc.public_subnets
}

output "private_subnet" {
  value = module.vpc.private_subnets
}

output "db_subnet_groups" {
  value = module.vpc.db_subnet_groups
}

output "s3_bucket" {
  value = {
    bucket_arn = aws_s3_bucket.main.arn
    bucket_prefixes = local.prefixes_map
  }
}

output "ssh_key" {
  value = {
    key_name = local.ssh_key_name
    key_file_path = local.ssh_key_file_path
  }
}

output "security_groups_for_vpc_network" {
  value = module.vpc.security_groups_for_vpc_network
}

output "security_groups_for_all" {
  value = module.vpc.security_groups_for_all
}

output "roles_anywhere_trust_anchor_arn" {
  value = one(module.roles_anywhere[*].trust_anchor_arn)
}

output "roles_anywhere_role_arns" {
  value = one(module.roles_anywhere[*].role_arns)
}

output "roles_anywhere_profile_arns" {
  value = one(module.roles_anywhere[*].profile_arns)
}

output "roles_anywhere_aws_config_snippet" {
  value = one(module.roles_anywhere[*].aws_config_snippet)
}


