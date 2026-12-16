output "caller_identity" {
  value = {
    account_id = data.aws_caller_identity.current.account_id
    arn        = data.aws_caller_identity.current.arn
    user_id    = data.aws_caller_identity.current.user_id
  }
}

output "ec2_details" {
  description = "Details of ec2 instance created."
  value = module.ec2.ec2_details
}

output "ssh_connection" {
  description = "ssh connection command"
  value = " ssh ${local.ssh_user}@${module.ec2.ec2_details.public_ip} -i ~/.ssh/${local.ssh_key_filename} "
}

output "postgres_connection" {
  description = "postgres connection command"
  value = " PGPASSWORD=\"$TF_VAR_my_password\" psql -h ${module.ec2.ec2_details.public_ip} -p 5432 -U postgres -d postgres "
}



