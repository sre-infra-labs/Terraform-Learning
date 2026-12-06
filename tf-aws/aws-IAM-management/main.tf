terraform {
  required_providers {
    aws = {
      source = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
  backend "s3" {
    bucket = "backups--ajaydwivedi"
    key = "tf-backups/aws-IAM-management.tfstate"
    region = "ap-south-1"
    # use_lockfile = true # disable this to obtain password from state file
    encrypt = true
  }
}

provider "aws" {
  region = "ap-south-1"
}

locals {
  users_data = yamldecode(file("./users.yaml")).users

  user_role_pair = flatten([for user in local.users_data: [for role in user.roles: {
                      username = user.username
                      role = role
                    }]])
}

# Creating users
resource "aws_iam_user" "users" {
  for_each = toset(local.users_data[*].username) # we get each.key and each.value
  name = each.value
}

# Password creation
resource "aws_iam_user_login_profile" "profile" {
  for_each = aws_iam_user.users
  user = each.value.name
  password_length = 12

  lifecycle {
    ignore_changes = [
      password_length,
      password_reset_required,
      pgp_key
     ]
  }
}

# Attach policy
resource "aws_iam_user_policy_attachment" "policies" {
  for_each = {
    for pair in local.user_role_pair:
      "${pair.username}-${pair.role}" => pair
  }

  # baburao-AmazonS3ReadOnlyAccess = {username: baburao, role = AmazonS3ReadOnlyAccess}
  # baburao-AWSBillingReadOnlyAccess = {username: baburao, role = AWSBillingReadOnlyAccess}

  user = aws_iam_user.users[each.value.username].name
  policy_arn = "arn:aws:iam::aws:policy/${each.value.role}"
}

output "output" {
  value = local.user_role_pair
}

