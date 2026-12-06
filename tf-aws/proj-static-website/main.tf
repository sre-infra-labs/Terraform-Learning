terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "3.9.1"
    }
  }
  backend "s3" {
    bucket = "backups--ajaydwivedi"
    key = "tf-backups/proj-static-website.tfstate"
    region = "ap-south-1"
    use_lockfile = true
    encrypt = true
  }
}

resource "random_id" "rand_id" {
  byte_length = 8
}

# Configure the AWS Provider
provider "aws" {
  region = "ap-south-1"
}

resource "aws_s3_bucket" "mywebapp-bucket" {
  bucket = "mywebapp-${random_id.rand_id.hex}"

  tags = {
    Owner = "ajay.dwivedi2007@gmail.com"
  }
}

resource "aws_s3_bucket_public_access_block" "mywebapp_public_access" {
  bucket = aws_s3_bucket.mywebapp-bucket.id

  block_public_acls       = false
  block_public_policy     = false
  ignore_public_acls      = false
  restrict_public_buckets = false
}

resource "aws_s3_bucket_policy" "mywebapp_public_policy" {
  bucket = aws_s3_bucket.mywebapp-bucket.id

  policy = jsonencode(
    {
      Version = "2012-10-17",
      Statement = [
          {
              Sid = "PublicReadGetObject",
              Effect = "Allow",
              Principal = "*",
              Action = "s3:GetObject",
              "Resource" = "arn:aws:s3:::${aws_s3_bucket.mywebapp-bucket.id}/*"
          }
      ]
    }
  )
}

resource "aws_s3_bucket_website_configuration" "mywebapp_config" {
  bucket = aws_s3_bucket.mywebapp-bucket.id

  index_document {
    suffix = "index.html"
  }

  # error_document {
  #   key = "error.html"
  # }

  # routing_rule {
  #   condition {
  #     key_prefix_equals = "docs/"
  #   }
  #   redirect {
  #     replace_key_prefix_with = "documents/"
  #   }
  # }
}


resource "aws_s3_object" "index_file" {
  bucket = aws_s3_bucket.mywebapp-bucket.bucket
  source = "./index.html"
  key = "index.html"
  content_type = "text/html"
}

resource "aws_s3_object" "styles_css" {
  bucket = aws_s3_bucket.mywebapp-bucket.bucket
  source = "./styles.css"
  key = "styles.css"
  content_type = "text/css"
}

output "Output-Message" {
  value = "Static site http://${aws_s3_bucket_website_configuration.mywebapp_config.website_endpoint} is published using s3 bucket [${aws_s3_bucket.mywebapp-bucket.id}]."
}


