output "iam_group_details" {
  description = "Details of iam group, users, permissions & s3 bucket policy."
  value = {
    for group_key, mod in module.iam_users : group_key => mod.iam_group_details
  }
}

