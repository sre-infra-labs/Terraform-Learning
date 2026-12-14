data "aws_caller_identity" "current" {}

locals {
  iam_groups = {
    devops = {
      owner_email = "devops@ajaydwivedi.com"
      group_permissions   = ["AdministratorAccess"]
      group_bucket_prefix = null
      users = {
        ajayd = {
          owner_email = "ajay.dwivedi@ajaydwivedi.com"
          full_name   = "Ajay Dwivedi"
        },
        sushilk = {
          owner_email = "sushil.kumar@ajaydwivedi.com"
          full_name   = "Sushil Kumar"
        }
      }
    }

    dba = {
      owner_email = "dba@ajaydwivedi.com"
      group_permissions   = ["AmazonEC2FullAccess", "AmazonRDSFullAccess", "AWSLambda_FullAccess"]
      group_bucket_prefix = "db-backups--ajaydwivedi"
      users = {
        anilk = {
          owner_email = "anil.kumar@ajaydwivedi.com"
          full_name   = "Anil Kumar"
        },
        venkatm = {
          owner_email = "venkat.muddu@ajaydwivedi.com"
          full_name   = "Venkat Muddu"
        }
      }
    }

    data-engineers = {
      owner_email = "data_engineers@ajaydwivedi.com"
      group_permissions   = ["AWSLambda_FullAccess", "AmazonRDSFullAccess", "AmazonECS_FullAccess"]
      group_bucket_prefix = "data-engineering--ajaydwivedi/bcp-imports"
      users = {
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
  }
}

module "iam_users" {
  source   = "./modules/iam-group-users"
  for_each = local.iam_groups

  group = each.key
  group_owner_email = each.value.owner_email
  group_permissions   = each.value.group_permissions
  group_bucket_prefix = each.value.group_bucket_prefix
  users               = each.value.users
}
