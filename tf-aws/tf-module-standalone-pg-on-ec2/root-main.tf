data "aws_caller_identity" "current" {}

locals {
  ports_to_open = {
    "0.0.0.0/0" = {
      "postgres"  = "tcp/5432"
      "ssh"       = "tcp/22"
    }
  }

  account_id          = data.aws_caller_identity.current.account_id
  is_emulator_active  = local.account_id == "000000000000" ? true : false
  ssh_key_filename    = "${local.is_emulator_active?"floci":"aws"}-${var.ssh_key_name}.pem"
  ssh_user            = local.is_emulator_active ? "root" : "ec2-user"

  pg_major_version    = 17
}

module "standalone-pg-on-ec2" {
  source          = "./modules/standalone-pg-on-ec2"

  instance_name   = "my-postgres"
  ami             = "ami-0593d733c2fc5bd2e" # Amazon Linux 2 AMI
  instance_type   = "t2.micro"
  ssh_key_name    = var.ssh_key_name
  vpc             = var.vpc
  vpc_subnet      = "public-subnet-az1"
  # sgs             = ["postgres","ssh"]
  ports_to_open   = local.ports_to_open
  owner           = var.owner_email

  pg_major_version    = local.pg_major_version

  # user_data       = <<-EOF
  #   #!/bin/bash
  #   sudo yum install nginx -y
  #   sudo systemctl enable --now nginx
  # EOF
}

