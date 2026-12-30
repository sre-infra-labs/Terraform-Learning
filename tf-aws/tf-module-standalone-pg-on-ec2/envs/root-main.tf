data "aws_caller_identity" "current" {}

locals {
  ports_to_open = {
    "0.0.0.0/0" = {
      "postgres"  = "tcp/5432"
      "ssh"       = "tcp/22"
      "pgadmin"   = "tcp/8080"
      "rdp"       = "tcp/3389"
      "test"      = "tcp/8082"
    },
    "10.0.0.0/16" = {
      "mysql"     = "tcp/3306"

    }
  }

  account_id          = data.aws_caller_identity.current.account_id
  is_emulator_active  = local.account_id == "000000000000" ? true : false
  ssh_key_filename    = "${local.is_emulator_active?"floci":"aws"}-${var.ssh_key_name}.pem"
  ssh_user            = local.is_emulator_active ? "root" : "ec2-user"

  pg_major_version    = 17

  # floci only: Docker DNS name of the floci-aws container. Resolves on floci_default, and unlike
  # an IP it stays valid when floci restarts and Docker reassigns container addresses.
  floci_endpoint_host = "floci-aws"

  # floci only: point the AWS CLI on the instance at the floci gateway in the VPC.
  # Without this, the CLI sends floci's fake credentials to real AWS and fails with InvalidClientTokenId.
  floci_user_data = <<-EOT
    # floci only: send AWS CLI calls to the floci gateway instead of real AWS
    # Login shells (su -, ssh) do not inherit the container env, so the region and the IMDS endpoint
    # used for the instance profile must be set here too.
    cat > /etc/profile.d/floci.sh <<'FLOCI_ENV'
    export AWS_ENDPOINT_URL=http://${local.floci_endpoint_host}:4566
    export AWS_DEFAULT_REGION=ap-south-1
    export AWS_EC2_METADATA_SERVICE_ENDPOINT=http://${local.floci_endpoint_host}:9169
    FLOCI_ENV
    chmod 644 /etc/profile.d/floci.sh
  EOT
}

data "aws_region" "current" {}

# Created by tf-module-configure-after-rebuild (envs/iam-pgbackrest-s3.tf). Looked up by name so
# this module does not need the other module's state. Apply that module first.
data "aws_iam_instance_profile" "profile" {
  name = "pgbackrest-on-ec2-access-s3-profile"
}

data "aws_vpc" "selected" {
  filter {
    name   = "tag:Name"
    values = [var.vpc]
  }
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
  iam_instance_profile = data.aws_iam_instance_profile.profile.name

  # The 2/2 status-check wait is AWS-only; floci instances are usable as soon as they start.
  wait_for_status_checks = !local.is_emulator_active
  # floci only: the apply fails if SSH on the new instance is not reachable.
  ssh_port_check         = local.is_emulator_active

  # user_data       = <<-EOF
  #   #!/bin/bash
  #   sudo yum install nginx -y
  #   sudo systemctl enable --now nginx
  # EOF
  # Changing this replaces the instance (user_data runs on first boot only).
  user_data        = local.is_emulator_active ? local.floci_user_data : null
}

# Point hosts.yaml at the instance after apply.
# Runs only on create/replace; there is no destroy provisioner, so terraform destroy leaves hosts.yaml alone.
# Uses the public IP when it is a real address (AWS), otherwise the private IP.
# floci reports public_ip as 127.0.0.1 (public_dns "localhost") for instances with a public IP,
# which is not reachable from the ansible host, so loopback addresses are skipped.
locals {
  ec2_public_ip   = module.ec2.ec2_details.public_ip
  ec2_private_ip  = module.ec2.ec2_details.private_ip
  has_public_ip   = local.ec2_public_ip != null && local.ec2_public_ip != "" && !startswith(local.ec2_public_ip, "127.")
  ansible_host_ip = local.has_public_ip ? local.ec2_public_ip : local.ec2_private_ip
}

resource "terraform_data" "update_ansible_hosts" {
  triggers_replace = [local.ansible_host_ip, local.is_emulator_active]

  # Fail the apply when floci gave the instance a loopback public IP (see above).
  lifecycle {
    precondition {
      condition     = !startswith(local.ec2_public_ip == null ? "" : local.ec2_public_ip, "127.")
      error_message = "Rebuild floci using docker compose as public ip is getting incorrectly assigned."
    }
  }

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

