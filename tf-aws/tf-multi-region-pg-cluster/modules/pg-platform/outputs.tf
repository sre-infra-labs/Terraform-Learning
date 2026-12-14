# STEP 7 - outputs re-exported from the internal modules.
# DR outputs are [] when enable_dr = false, so callers never need to check the flag.

output "db_writer_endpoint" {
  description = "The DB VIP (writer NLB DNS name)"
  # TODO: module.pg_nlb.writer_dns_name
  value = null
}

output "app_url" {
  description = "Open this from your laptop"
  # TODO: "http://${module.app_tier.alb_dns_name}"
  value = null
}

output "primary_instance_ids" {
  description = "Use with: aws ssm start-session --target <id>"
  # TODO: module.pg_primary.node_instance_ids
  value = null
}

output "primary_private_ips" {
  # TODO: module.pg_primary.node_private_ips
  value = null
}

output "app_instance_ids" {
  # TODO: module.app_tier.app_instance_ids
  value = null
}

output "dr_instance_ids" {
  # TODO: flatten(module.pg_dr[*].node_instance_ids)   (gives [] when enable_dr = false)
  value = null
}

output "backup_bucket_name" {
  # TODO: module.backup.bucket_name
  value = null
}

output "peering_connection_id" {
  # TODO: one(module.peering[*].peering_connection_id)  (null when enable_dr = false)
  value = null
}
