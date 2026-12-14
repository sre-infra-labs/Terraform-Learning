# IAM Management Using Terraform

Create a terraform module.

Create group, assign permissions to the group.

Create users, and add them to the group.

## To deplay on AWS

```bash
cd /stale-storage/GitHub/Terraform-Learning/tf-aws/tf-module-iam-group-users
ln -f -s provider.tf.aws provider.tf

# work in [aws] workspace
terraform workspace show
terraform workspace list
terraform workspace new aws
terraform workspace select aws
```

## To deploy on Floci (local AWS Emulator)

```bash
cd /stale-storage/GitHub/Terraform-Learning/tf-aws/tf-module-iam-group-users
ln -f -s provider.tf.floci provider.tf

# work in [floci] workspace
terraform workspace show
terraform workspace list
terraform workspace new floci
terraform workspace select floci
```

## Sample INPUT

```terraform
iam_group_users = {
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
```

