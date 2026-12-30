# IAM Roles Anywhere for on-prem devices (module: ../modules/roles-anywhere).
module "roles_anywhere" {
  source = "../../modules/roles-anywhere"

  ca_certificate         = var.ca_certificate
  pgbackrest_bucket_name = aws_s3_bucket.main.bucket
  cn_pgbackrest          = ["sqlbuntu","sqlred"]
}


