# STEP 8 - root outputs. Values are read from the wrapper module only.
# DB nodes have no public IPs: use the instance ids with SSM or EC2 Instance Connect.

output "app_url" {
  description = "Open this in your browser (the ALB)"
  # TODO: value = module.pg_platform.app_url
  value = null
}

output "db_writer_endpoint" {
  description = "The DB VIP (writer NLB). The app and the DR standby connect here."
  # TODO: value = module.pg_platform.db_writer_endpoint
  value = null
}

output "primary_instance_ids" {
  description = "DB node instance ids (aws ssm start-session --target <id>)"
  # TODO: value = module.pg_platform.primary_instance_ids
  value = null
}

output "app_instance_ids" {
  description = "App node instance ids"
  # TODO: value = module.pg_platform.app_instance_ids
  value = null
}

output "dr_instance_ids" {
  description = "DR node instance ids (empty when enable_dr = false)"
  # TODO: value = module.pg_platform.dr_instance_ids
  value = null
}

output "backup_bucket_name" {
  description = "pgbackrest S3 bucket"
  # TODO: value = module.pg_platform.backup_bucket_name
  value = null
}

output "peering_connection_id" {
  description = "Cross-region VPC peering id (null when enable_dr = false)"
  # TODO: value = module.pg_platform.peering_connection_id
  value = null
}
