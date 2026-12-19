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

module "ec2" {
  source          = "../../modules/ec2"

  instance_name   = "my-postgres"
  ami             = "ami-0593d733c2fc5bd2e" # Amazon Linux 2 AMI
  instance_type   = "t2.micro"
  ssh_key_name    = var.ssh_key_name
  vpc             = var.vpc
  vpc_subnet      = "public-subnet-az1"
  # sgs             = ["postgres","ssh"]
  ports_to_open   = local.ports_to_open
  owner           = var.owner_email
  ansible_password = var.ansible_password

  # user_data       = <<-EOF
  #   #!/bin/bash
  #   sudo yum install nginx -y
  #   sudo systemctl enable --now nginx
  # EOF
}

# Point hosts.yaml at the instance after apply.
# Runs only on create/replace; there is no destroy provisioner, so terraform destroy leaves hosts.yaml alone.
# Uses the public IP when there is one (AWS), otherwise the private IP (floci).
locals {
  ansible_host_ip = coalesce(module.ec2.ec2_details.public_ip, module.ec2.ec2_details.private_ip)
}

resource "terraform_data" "update_ansible_hosts" {
  triggers_replace = [local.ansible_host_ip, local.is_emulator_active]

  # Sets the instance IP and floci_active (true on floci, false on AWS) in hosts.yaml
  provisioner "local-exec" {
    command = <<-EOT
      sed -i.bak -E 's/^([[:space:]]*ansible_host:).*/\1 ${local.ansible_host_ip}/' hosts.yaml && \
      sed -i.bak -E 's/^([[:space:]]*floci_active:).*/\1 ${local.is_emulator_active}/' hosts.yaml && \
      sed -i.bak -E 's/^([[:space:]]*ssh_command:.*@)[0-9.]+/\1${local.ansible_host_ip}/' hosts.yaml && \
      sed -i.bak -E 's/^([[:space:]]*psql_command:.*-h )[0-9.]+/\1${local.ansible_host_ip}/' hosts.yaml
    EOT
  }
}

