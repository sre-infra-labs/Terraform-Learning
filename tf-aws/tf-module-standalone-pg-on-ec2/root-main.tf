data "aws_caller_identity" "current" {}

module "standalone-pg-on-ec2" {
  source          = "./modules/standalone-pg-on-ec2"

  instance_name   = "my-postgres"
  ami             = "ami-0593d733c2fc5bd2e" # Amazon Linux 2 AMI
  instance_type   = "t2.micro"
  ssh_key_name    = var.ssh_key_name
  vpc             = var.vpc
  vpc_subnets     = ["private-subnet-az1","public-subnet-az1"]
  private_sgs     = ["postgres"]
  private_ports   = ["tcp/22"]
  public_sgs      = ["ssh"]
  public_ports    = ["tcp/5432"]

  owner           = var.owner_email

  user_data       = <<-EOF
    #!/bin/bash
    sudo yum install nginx -y
    sudo systemctl enable --now nginx
  EOF
}

