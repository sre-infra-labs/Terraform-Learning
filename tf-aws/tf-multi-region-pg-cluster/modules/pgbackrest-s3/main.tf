# STEP 5 - backup target + node IAM: S3 bucket for pgbackrest, and the IAM role / instance profile
# that every DB node uses. The role also gets SSM Session Manager access (laptop -> node, no SSH).
# IAM is global, so the same instance profile is used by nodes in both regions.

terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

# Bucket for pgbackrest repository
resource "aws_s3_bucket" "backup" {
  # TODO: bucket        = var.bucket_name
  # TODO: force_destroy = true   (lab only, so destroy works with backups inside)
  # TODO: tags
}

# Block all public access
resource "aws_s3_bucket_public_access_block" "backup" {
  # TODO: bucket = aws_s3_bucket.backup.id
  # TODO: block_public_acls, block_public_policy, ignore_public_acls, restrict_public_buckets = true
}

# IAM role that EC2 DB nodes assume
resource "aws_iam_role" "pg_node" {
  # TODO: name
  # TODO: assume_role_policy = jsonencode({ Statement = [{ Principal = { Service = "ec2.amazonaws.com" }, Action = "sts:AssumeRole" ... }] })
}

# Least-privilege policy: list the bucket, read/write/delete objects in it
resource "aws_iam_policy" "pgbackrest" {
  # TODO: name
  # TODO: policy = jsonencode({
  #   s3:ListBucket        on aws_s3_bucket.backup.arn
  #   s3:GetObject, s3:PutObject, s3:DeleteObject on "${aws_s3_bucket.backup.arn}/*"
  # })
}

resource "aws_iam_role_policy_attachment" "pgbackrest" {
  # TODO: role = aws_iam_role.pg_node.name, policy_arn = aws_iam_policy.pgbackrest.arn
}

# SSM Session Manager: lets you open a shell / port-forward to a private node from your laptop.
# Policy ARN: arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore
resource "aws_iam_role_policy_attachment" "ssm" {
  # TODO: role = aws_iam_role.pg_node.name
  # TODO: policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

# Instance profile = the object you attach to EC2 instances
resource "aws_iam_instance_profile" "pg_node" {
  # TODO: name, role = aws_iam_role.pg_node.name
}
