This is complete config to work with this module.

USAGE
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



