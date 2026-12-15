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

output "s3_bucket" {
  value = {
    bucket_arn = aws_s3_bucket.main.arn
    bucket_prefixes = local.prefixes_map
  }
}

output "ssh_key" {
  value = {
    key_name = terraform_data.ssh_key_pair.input.key_name
    key_file_path = "~/.ssh/${terraform_data.ssh_key_pair.input.key_filename}"
  }
}

output "name" {
  value = module.vpc.security_groups
}


