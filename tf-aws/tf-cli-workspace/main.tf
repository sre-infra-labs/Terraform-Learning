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
}

resource "random_id" "rand_id" {
  byte_length = 8
}

# Configure the AWS Provider
provider "aws" {
  region = "ap-south-1"
}

resource "aws_s3_bucket" "demo-bucket" {
  bucket = "demo-bucket-${terraform.workspace}-${random_id.rand_id.hex}"

  tags = {
    Owner = "ajay.dwivedi2007@gmail.com"
    Env = terraform.workspace
  }
}

# resource "aws_s3_object" "bucket-data" {
#   bucket = aws_s3_bucket.demo-bucket.bucket
#   source = "./myfile.txt"
#   key = "tf-uploads/mydata.txt"
# }

# output "aws_s3_bucket_name" {
#   value = aws_s3_bucket.demo-bucket.arn
# }
# output "rand_id" {
#   value = random_id.rand_id.hex
# }
