# create s3 bucket prefixes variable
locals {
  prefixes = [
    "personal/",
    "pgbackrest/",
    "tf-backups/"
  ]

  prefixes_map = {
    for idx, prefix in local.prefixes: tostring(idx+1) => prefix
  }

  force_destroy = local.is_emulator_active ? true : false

  photograph_path = "../../extras/Photo-Passport-Size-smaller.png"
}

# create s3 bucket needed
resource "aws_s3_bucket" "main" {
  bucket = var.s3_bucket
  bucket_namespace = "global"

  force_destroy = local.force_destroy

  tags = {
    Name = var.s3_bucket
    Owner = var.owner_email
    Env = "prod"
  }
}

# Create the empty folder prefixes
resource "aws_s3_object" "folders" {
  for_each = toset(local.prefixes)

  bucket = aws_s3_bucket.main.id
  key = each.value
  content_type = "application/x-directory"
}

# upload photograph on s3 bucket
resource "aws_s3_object" "photograph" {
  bucket       = aws_s3_bucket.main.id
  key          = "personal/photograph.png"
  source       = local.photograph_path
  content_type = "image/png"
  source_hash  = filemd5(local.photograph_path)
}


