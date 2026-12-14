data "aws_caller_identity" "current" {}

module "iam_users" {
  source = "./modules/iam-users"

  group = "devops"
  group_permissions = ["AdministratorAccess"]
  # group_bucket_prefix = null

  users = {
    ajayd = {
      owner_email = "ajay.dwivedi@ajaydwivedi.com"
      full_name = "Ajay Dwivedi"
    },
    sushilk = {
      owner_email = "sushil.kumar@ajaydwivedi.com"
      full_name = "Sushil Kumar"
    }
  }
}

module "iam_users" {
  source = "./modules/iam-users"

  group = "dba"
  group_permissions = ["AmazonEC2FullAccess","AmazonRDSFullAccess","AWSLambda_FullAccess"]
  group_bucket_prefix = "db_backups--ajaydwivedi/"

  users = {
    anilk = {
      owner_email = "anil.kumar@ajaydwivedi.com"
      full_name = "Anil Kumar"
    },
    venkatm = {
      owner_email = "venkat.muddu@ajaydwivedi.com"
      full_name = "Venkat Muddu"
    }
  }
}

module "iam_users" {
  source = "./modules/iam-users"

  group = "data-engineers"
  group_permissions = ["AWSLambda_FullAccess","AmazonRDSFullAccess","AmazonECS_FullAccess"]
  group_bucket_prefix = "data-engineering--ajaydwivedi/bcp-imports"

  users = {
    anantd = {
      owner_email = "anant.dwivedi@ajaydwivedi.com"
      full_name = "Anant Dwivedi"
    },
    saanvid = {
      owner_email = "saanvi.dwivedi@ajaydwivedi.com"
      full_name = "Saanvi Dwivedi"
    }
  }
}


