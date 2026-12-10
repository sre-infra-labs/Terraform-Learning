# create s3 bucket prefixes variable
locals {
  prefixes = [
    "personal/",
    "pgbackrest/",
    "tf-backups/"
  ]
}

output "prefixes" {
  value = [
    for prefix in local.prefixes: "create prefix ${prefix}.."
  ]
}

# create s3 bucket needed
resource "aws_s3_bucket" "main" {
  bucket = var.s3_bucket
  bucket_namespace = "global"

  force_destroy = true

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
  source       = "./extras/Photo-Passport-Size-smaller.png"
  content_type = "image/png"
  etag         = filemd5("./extras/Photo-Passport-Size-smaller.png")
}


