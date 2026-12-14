output "iam_group_details" {
  description = "iam group details"
  value = {
    group_name = var.group
    group_owner_email = var.group_owner_email
    group_permissions = aws_iam_group_policy_attachment.permissions[*].policy_arn
    group_users = { for user in aws_iam_user.users: user.id => user.arn }
    # group_s3_policy = (local.s3_bucket == null ? null : aws_iam_policy.s3_policy[*].name)
    group_s3_policy = one(aws_iam_policy.s3_policy[*].arn)
    # group_s3_bucket = (local.s3_bucket!=null ? local.bucket_exists ? data.aws_s3_bucket.existing[0].id : aws_s3_bucket.main[0].id : null)
    group_s3_bucket   = try(data.aws_s3_bucket.existing[0].id, aws_s3_bucket.main[0].id, null)
  }
}

