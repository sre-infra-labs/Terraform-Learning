terraform {
  required_providers {
    aws = {
        source = "hashicorp/aws"
        version = ">= 6.0"
    }
  }
}

provider "aws" {
  region = "ap-south-1"
}

# 1. Generate the password in memory
ephemeral "random_password" "db_password" {
  length  = 20
  special = true
}

# 2. Set it on the RDS instance (write-only)
resource "aws_db_instance" "example" {
  identifier          = "prod-postgres-db"
  engine              = "postgres"
  instance_class      = "db.t4g.micro"
  allocated_storage   = 20
  username            = "dbadmin"
  password_wo         = ephemeral.random_password.db_password.result
  password_wo_version = 1
  skip_final_snapshot = true
}

# 3. Store the same password in AWS Secrets Manager (also write-only!)
resource "aws_secretsmanager_secret" "db_creds" {
  name = "prod/postgres/credentials"
  recovery_window_in_days = 0
}

resource "aws_secretsmanager_secret_version" "db_creds" {
  secret_id = aws_secretsmanager_secret.db_creds.id

  # secret_string_wo keeps the secret out of Terraform state too
  secret_string_wo = jsonencode({
    username = aws_db_instance.example.username
    password = ephemeral.random_password.db_password.result
    host     = aws_db_instance.example.address
  })
  secret_string_wo_version = 1
}


