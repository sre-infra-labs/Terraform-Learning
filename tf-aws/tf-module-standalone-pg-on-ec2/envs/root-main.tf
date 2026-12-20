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

  # floci only: the floci-aws gateway's address on this VPC's Docker network, found at plan time.
  # Empty on real AWS (the external lookup below is not run there). The module call only uses
  # floci_user_data when is_emulator_active, so the empty value is never written anywhere.
  floci_gateway_ip = try(data.external.floci_gateway[0].result.ip, "")

  # floci only: point the AWS CLI on the instance at the floci gateway in the VPC.
  # Without this, the CLI sends floci's fake credentials to real AWS and fails with InvalidClientTokenId.
  floci_user_data = <<-EOT
    # floci only: send AWS CLI calls to the floci gateway instead of real AWS
    echo 'export AWS_ENDPOINT_URL=http://${local.floci_gateway_ip}:4566' > /etc/profile.d/floci.sh
    chmod 644 /etc/profile.d/floci.sh
  EOT
}

data "aws_region" "current" {}

data "aws_vpc" "selected" {
  filter {
    name   = "tag:Name"
    values = [var.vpc]
  }
}

# Floci names each VPC's Docker network floci-aws-vpc-4566-<region>-<vpc-id>.
# Only looked up when running against floci.
data "external" "floci_gateway" {
  count   = local.is_emulator_active ? 1 : 0
  program = ["python3", "${path.root}/../scripts/floci-gateway-ip.py"]

  query = {
    network          = "floci-aws-vpc-4566-${data.aws_region.current.region}-${data.aws_vpc.selected.id}"
    # floci-aws is not always on the VPC network; EC2 instances are always on floci_default.
    fallback_network = "floci_default"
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

