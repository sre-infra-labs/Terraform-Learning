output "trust_anchor_arn" {
  value = aws_rolesanywhere_trust_anchor.this.arn
}

output "role_arns" {
  value = { for k, r in aws_iam_role.this : k => r.arn }
}

output "profile_arns" {
  value = { for k, p in aws_rolesanywhere_profile.this : k => p.arn }
}

# Paste into ~/.aws/config on each device, replacing the cert/key paths.
output "aws_config_snippet" {
  value = join("\n", [
    for k in sort(keys(local.profiles)) : join("\n", [
      "[profile ${var.name_prefix}-${k}]",
      "credential_process = aws_signing_helper credential-process --certificate /path/to/device.crt --private-key /path/to/device.key --trust-anchor-arn ${aws_rolesanywhere_trust_anchor.this.arn} --profile-arn ${aws_rolesanywhere_profile.this[k].arn} --role-arn ${aws_iam_role.this[k].arn}",
      "region = ${local.region}",
      "",
    ])
  ])
}
