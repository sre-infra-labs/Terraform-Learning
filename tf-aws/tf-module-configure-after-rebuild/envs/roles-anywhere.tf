# IAM Roles Anywhere for on-prem devices (module: ../modules/roles-anywhere).
# Skipped on floci: the emulator does not implement RolesAnywhere.
# Existing AWS state moves from module.roles_anywhere to module.roles_anywhere[0].
moved {
  from = module.roles_anywhere
  to   = module.roles_anywhere[0]
}

module "roles_anywhere" {
  count  = local.is_emulator_active ? 0 : 1
  source = "../../modules/roles-anywhere"

  ca_certificate         = var.ca_certificate
  pgbackrest_bucket_name = aws_s3_bucket.main.bucket
  cn_pgbackrest          = ["sqlbuntu","sqlred"]
}


