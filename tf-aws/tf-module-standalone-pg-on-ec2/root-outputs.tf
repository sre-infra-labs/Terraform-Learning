output "caller_identity" {
  value = {
    account_id = data.aws_caller_identity.current.account_id
    arn        = data.aws_caller_identity.current.arn
    user_id    = data.aws_caller_identity.current.user_id
  }
}

# output "iam_group_details" {
#   description = "Details of iam group, users, permissions & s3 bucket policy."
#   value = {
#     for group_key, mod in module.iam_users : group_key => mod.iam_group_details
#   }
# }






