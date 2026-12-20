# IAM for pgbackrest on EC2 (Cloud-Learning guide: IAM--access-s3-bucket-from-ec2.md, steps 2-6).
# Step 1 (bucket) is aws_s3_bucket.main in s3-bucket-objects.tf.
# Step 7 (attach the profile to an instance) lives in tf-module-standalone-pg-on-ec2.

locals {
  pgbackrest_role_name        = "pgbackrest-on-ec2-access-s3-role"
  pgbackrest_policy_name      = "pgbackrest-on-ec2-access-s3-policy"
  pgbackrest_instance_profile = "pgbackrest-on-ec2-access-s3-profile"
  pgbackrest_bucket_prefix    = "pgbackrest"
}

# Step 2 + 3: role that only the EC2 service may assume
resource "aws_iam_role" "pgbackrest" {
  name = local.pgbackrest_role_name

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid       = "AllowEC2InstanceAssumePgbackrest"
      Effect    = "Allow"
      Principal = { Service = "ec2.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })

  tags = {
    Owner = var.owner_email
  }
}

# Step 4: least privilege. ListBucket applies to the bucket ARN; object actions apply to bucket/*.
resource "aws_iam_policy" "pgbackrest_s3" {
  name = local.pgbackrest_policy_name

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "ListPgbackrestPrefix"
        Effect   = "Allow"
        Action   = "s3:ListBucket"
        Resource = aws_s3_bucket.main.arn
        Condition = {
          StringLike = {
            "s3:prefix" = [
              local.pgbackrest_bucket_prefix,
              "${local.pgbackrest_bucket_prefix}/*"
            ]
          }
        }
      },
      {
        Sid      = "ReadWritePgbackrestObjects"
        Effect   = "Allow"
        Action   = ["s3:GetObject", "s3:PutObject", "s3:DeleteObject"]
        Resource = "${aws_s3_bucket.main.arn}/${local.pgbackrest_bucket_prefix}/*"
      }
    ]
  })
}

# Step 5: attach the policy to the role
resource "aws_iam_role_policy_attachment" "pgbackrest_s3" {
  role       = aws_iam_role.pgbackrest.name
  policy_arn = aws_iam_policy.pgbackrest_s3.arn
}

# Step 6: EC2 attaches instance profiles, not roles
resource "aws_iam_instance_profile" "pgbackrest" {
  name = local.pgbackrest_instance_profile
  role = aws_iam_role.pgbackrest.name
}
