data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

locals {
  account_id = data.aws_caller_identity.current.account_id
  region     = data.aws_region.current.region

  # One role + one profile per access tier.
  profiles = {
    pgbackrest = { cn = var.cn_pgbackrest, duration_seconds = 3600 }
    admin      = { cn = var.cn_admin, duration_seconds = 3600 }
    rds        = { cn = var.cn_rds, duration_seconds = 3600 }
  }
}

resource "aws_rolesanywhere_trust_anchor" "this" {
  name    = "${var.name_prefix}-labnetwork-ca"
  enabled = true

  source {
    source_type = "CERTIFICATE_BUNDLE"

    source_data {
      x509_certificate_data = var.ca_certificate
    }
  }
}

# Trust policy: only Roles Anywhere using this trust anchor, and only a device
# certificate whose subject CN matches the dummy CN for that role.
resource "aws_iam_role" "this" {
  for_each = local.profiles

  name = "${var.name_prefix}-ra-${each.key}"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid       = "AllowRolesAnywhere"
      Effect    = "Allow"
      Principal = { Service = "rolesanywhere.amazonaws.com" }
      Action    = ["sts:AssumeRole", "sts:TagSession", "sts:SetSourceIdentity"]
      Condition = {
        ArnEquals = {
          "aws:SourceArn" = aws_rolesanywhere_trust_anchor.this.arn
        }
        StringEquals = {
          "aws:PrincipalTag/x509Subject/CN" = each.value.cn
        }
      }
    }]
  })
}

# ---- pgbackrest: S3 access to one prefix only ----
resource "aws_iam_role_policy" "pgbackrest_s3" {
  name = "pgbackrest-s3-policy"
  role = aws_iam_role.this["pgbackrest"].id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "ListPgbackrestPrefix"
        Effect   = "Allow"
        Action   = "s3:ListBucket"
        Resource = "arn:aws:s3:::${var.pgbackrest_bucket_name}"
        Condition = {
          StringLike = {
            "s3:prefix" = [
              var.pgbackrest_prefix,
              "${var.pgbackrest_prefix}/*"
            ]
          }
        }
      },
      {
        Sid      = "ReadWritePgbackrestObjects"
        Effect   = "Allow"
        Action   = ["s3:GetObject", "s3:PutObject", "s3:DeleteObject"]
        Resource = "arn:aws:s3:::${var.pgbackrest_bucket_name}/${var.pgbackrest_prefix}/*"
      }
    ]
  })
}

# ---- admin: full administrator access ----
resource "aws_iam_role_policy_attachment" "admin" {
  role       = aws_iam_role.this["admin"].name
  policy_arn = "arn:aws:iam::aws:policy/AdministratorAccess"
}

# ---- rds: IAM database authentication only ----
resource "aws_iam_role_policy" "rds_connect" {
  name = "rds-iam-connect"
  role = aws_iam_role.this["rds"].id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid    = "RdsIamConnect"
      Effect = "Allow"
      Action = "rds-db:connect"
      Resource = [
        for id in var.rds_dbi_resource_ids :
        "arn:aws:rds-db:${local.region}:${local.account_id}:dbuser:${id}/${var.rds_db_user}"
      ]
    }]
  })
}

# Profiles: what Roles Anywhere hands out. Each profile maps to one role.
resource "aws_rolesanywhere_profile" "this" {
  for_each = local.profiles

  name             = "${var.name_prefix}-${each.key}"
  enabled          = true
  role_arns        = [aws_iam_role.this[each.key].arn]
  duration_seconds = each.value.duration_seconds
}
