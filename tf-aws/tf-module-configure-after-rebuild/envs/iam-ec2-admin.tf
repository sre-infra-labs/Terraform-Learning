# Administrator role for EC2 instances (lets aws cli on the instance run as admin).
# Same pattern as iam-pgbackrest-s3.tf. Attach the profile to an instance in
# tf-module-standalone-pg-on-ec2 via iam_instance_profile.

locals {
  ec2_admin_role_name        = "ec2-admin-role"
  ec2_admin_instance_profile = "ec2-admin-profile"
}

# Only the EC2 service may assume this role
resource "aws_iam_role" "ec2_admin" {
  name = local.ec2_admin_role_name

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid       = "AllowEC2InstanceAssumeAdmin"
      Effect    = "Allow"
      Principal = { Service = "ec2.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })
}

# Full administrator access, same managed policy as the Roles Anywhere admin role
resource "aws_iam_role_policy_attachment" "ec2_admin" {
  role       = aws_iam_role.ec2_admin.name
  policy_arn = "arn:aws:iam::aws:policy/AdministratorAccess"
}

# EC2 attaches instance profiles, not roles
resource "aws_iam_instance_profile" "ec2_admin" {
  name = local.ec2_admin_instance_profile
  role = aws_iam_role.ec2_admin.name
}
