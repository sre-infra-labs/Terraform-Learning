# IAM Management Using Terraform

Create a terraform module.

Create group, assign permissions to the group.

Create users, and add them to the group.

iam_group_users = {
  devops = {
    permissions = ["AdministratorAccess"],
    users = ["Ajay", "Sushil"]
  },
  dba = {
    permissions = ["AmazonEC2FullAccess","AmazonRDSFullAccess","AWSLambda_FullAccess"],
    users = ["Anil", "Muddu"],
    s3_bucket = "db_backups--ajaydwivedi/"
  },
  data-engineers = {
    permissions = ["AWSLambda_FullAccess","AmazonRDSFullAccess","AmazonECS_FullAccess"],
    users = ["Anant", "Saanvi"],
    s3_bucket = "data-engineering--ajaydwivedi/bcp-imports"
  }
}


