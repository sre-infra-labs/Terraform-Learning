# terraform-aws-standalone-pg-on-ec2

## Overview

This terraform module creates an IAM group, assigns it specified native aws permissions, creates iam users, adds users to the group, and provides access to s3 bucket by creating custom policy.

## Features

- Creates an IAM group
- Assigns specified aws native permissions to the iam group
- Creates IAM users
- Adds IAM users to the IAM group
- Creates the s3 bucket if missing
- Provides access to s3 bucket for IAM group

## Usage

```terraform
provider "aws" {
  region = "ap-south-1"
}

module "iam_users" {
  source              = "./modules/iam-group-users"

  group               = "data-engineers"
  group_owner_email   = "data_engineers@ajaydwivedi.com"
  group_permissions   = ["AWSLambda_FullAccess", "AmazonRDSFullAccess", "AmazonECS_FullAccess"]
  group_bucket_prefix = "data-engineering--ajaydwivedi/bcp-imports"
  users               = {
                          anantd = {
                            owner_email = "anant.dwivedi@ajaydwivedi.com"
                            full_name   = "Anant Dwivedi"
                          },
                          saanvid = {
                            owner_email = "saanvi.dwivedi@ajaydwivedi.com"
                            full_name   = "Saanvi Dwivedi"
                          }
                        }
}
```


