# create iam group
resource "aws_iam_group" "group" {
  name = var.group
  # path = "/users/"
}

# assign group permissions
resource "aws_iam_group_policy_attachment" "permissions" {
  count = length(var.group_permissions)

  group = aws_iam_group.group.id
  policy_arn = "arn:aws:iam::aws:policy/${var.group_permissions[count.index]}"
}

# create iam users
resource "aws_iam_user" "users" {
  for_each = var.users
  name = each.key

  tags = {
    FullName = each.value.full_name
    Owner = each.value.owner_email
  }
}

# add iam users to iam group
resource "aws_iam_user_group_membership" "membership" {
  for_each = var.users
  user = aws_iam_user.users[each.key].id

  groups = [aws_iam_group.group.id]
}


# *****************************************************************************
# create the bucket (+prefix) if not exists. then assign read/write access to s3 bucket for group
# *****************************************************************************

# create local variables
locals {
  # Split on the first "/" (max 2 parts: [bucket, prefix])
  bucket_parts = var.group_bucket_prefix != null ? split("/", var.group_bucket_prefix) : []

  s3_bucket        = length(local.bucket_parts) > 0 ? local.bucket_parts[0] : null
  s3_bucket_prefix = length(local.bucket_parts) > 1 ? join("/", slice(local.bucket_parts, 1, length(local.bucket_parts))) : null
  has_prefix       = local.s3_bucket_prefix != null && local.s3_bucket_prefix != ""
  bucket_owner     = var.group_owner_email
}

# get all s3 buckets if var.group_bucket_prefix is provided
data "aws_s3_buckets" "all" {
  count = local.s3_bucket != null ? 1 : 0
}

locals {
  bucket_exists = local.s3_bucket != null ? contains(data.aws_s3_buckets.all[0].buckets, local.s3_bucket) : false
}

data "aws_s3_bucket" "existing" {
  count = local.bucket_exists ? 1 : 0

  bucket = local.s3_bucket
}

# List objects under the prefix only if the bucket exists AND a prefix was provided
data "aws_s3_objects" "prefix_check" {
  count = local.bucket_exists && local.has_prefix ? 1 : 0

  bucket   = local.s3_bucket
  prefix   = "${local.s3_bucket_prefix}/"
  max_keys = 1
}

locals {
  prefix_exists = (
    local.bucket_exists && local.has_prefix
    ? length(data.aws_s3_objects.prefix_check[0].keys) > 0
    : false
  )
}

# create s3 bucket needed
resource "aws_s3_bucket" "main" {
  count = local.bucket_exists ? 0 : 1

  bucket = local.s3_bucket
  bucket_namespace = "global"

  # force_destroy = true

  tags = {
    Name = local.s3_bucket
    Owner = local.bucket_owner
  }
}

# Create the empty folder prefixes
resource "aws_s3_object" "folders" {
  count = local.has_prefix && !local.prefix_exists ? 1 : 0

  # existing bucket -> from data block, newly created bucket -> from resource block
  bucket = local.bucket_exists ? data.aws_s3_bucket.existing[0].id : aws_s3_bucket.main[0].id
  key = local.s3_bucket_prefix
  content_type = "application/x-directory"
}

resource "aws_iam_policy" "s3_policy" {
  count = var.group_bucket_prefix != null ? 1 : 0

  name        = "${var.group}-s3-policy"
  description = "Policy to allow access to s3 bucket ${var.group_bucket_prefix} to iam group ${var.group}"

  policy = local.has_prefix ? jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "s3:ListBucket"
        ]
        Resource = "arn:aws:s3:::${local.s3_bucket}"
        Condition = {
          StringLike = {
            "s3:prefix" = [
              local.s3_bucket_prefix,
              "${local.s3_bucket_prefix}/*"
            ]
          }
        }
      },
      {
        Effect = "Allow"
        Action = [
          "s3:PutObject",
          "s3:GetObject",
          "s3:DeleteObject"
        ]
        Resource = "arn:aws:s3:::${local.s3_bucket}/${local.s3_bucket_prefix}/*"
      }
    ]
  }) : jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "s3:*"
        ]
        Resource = [
          "arn:aws:s3:::${local.s3_bucket}",
          "arn:aws:s3:::${local.s3_bucket}/*"
        ]
      }
    ]
  })
}

resource "aws_iam_group_policy_attachment" "attach_policy" {
  count = var.group_bucket_prefix != null ? 1 : 0

  group      = aws_iam_group.group.id
  policy_arn = aws_iam_policy.s3_policy[0].arn
}




