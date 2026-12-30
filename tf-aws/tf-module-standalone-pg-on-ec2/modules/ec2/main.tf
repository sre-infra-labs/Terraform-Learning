# get vpc id
data "aws_vpc" "selected" {
  tags = {
    Name = var.vpc
  }

  # filter {
  #   name = "tag:Name"
  #   values = [var.vpc]
  # }
}

# extract ingress port rules
locals {
  port_rules = merge([
    for cidr, rules in coalesce(var.ports_to_open, {}) : {
      for name, entry in rules : "${cidr}_${name}" => {
        cidr        = cidr
        description = name
        protocol    = lower(split("/", entry)[0])
        port        = tonumber(split("/", entry)[1])
      }
    }
  ]...)

  port_rules_list   = values(local.port_rules)
  get_public_ip     = strcontains(lower(var.vpc_subnet), "public") ? true : false
}

# get subnet
data "aws_subnets" "selected" {
  filter {
    name = "vpc-id"
    values = [data.aws_vpc.selected.id]
  }

  filter {
    name = "tag:Name"
    values = [var.vpc_subnet]
  }
}

# get security groups
data "aws_security_group" "selected" {
  for_each = toset(var.sgs)

  vpc_id = data.aws_vpc.selected.id
  name   = each.value
}

# create instance specific security group
resource "aws_security_group" "custom" {
  # count = length(local.port_rules_list) > 0 ? 1 : 0

  name        = "${var.instance_name}-sg"
  description = "Security group for default inbound/outbound rules, plus additional custom ports"
  vpc_id      = data.aws_vpc.selected.id

  tags = {
    Name = "${var.instance_name}-sg"
  }
}

# Self rule
resource "aws_vpc_security_group_ingress_rule" "allow_self" {
  security_group_id            = aws_security_group.custom.id
  description                  = "Allow all inbound traffic from self"
  ip_protocol                  = "-1"
  referenced_security_group_id = aws_security_group.custom.id
}

# Custom ports specified in Input parameters
resource "aws_vpc_security_group_ingress_rule" "custom" {
  for_each = local.port_rules

  description       = "Open ${each.value.description} port ${each.value.protocol}/${each.value.port} for cidr [${each.value.cidr}]"
  security_group_id = aws_security_group.custom.id
  cidr_ipv4         = each.value.cidr
  ip_protocol       = each.value.protocol
  from_port         = each.value.port
  to_port           = each.value.port
}

# Ipv4 Outbound rules
resource "aws_vpc_security_group_egress_rule" "allow_all_ipv4" {
  security_group_id = aws_security_group.custom.id
  description       = "Allow all outbound IPv4 traffic"
  ip_protocol       = "-1"
  cidr_ipv4         = "0.0.0.0/0"
}

# Ipv6 Outbound rules
resource "aws_vpc_security_group_egress_rule" "allow_all_ipv6" {
  security_group_id = aws_security_group.custom.id
  description       = "Allow all outbound IPv6 traffic"
  ip_protocol       = "-1"
  cidr_ipv6         = "::/0"
}


# extract subnet id, security group id
locals {
  subnet_id = data.aws_subnets.selected.ids[0]

  selected_sgs_id   = [for sg_key, sg_value in data.aws_security_group.selected: sg_value.id]
  custom_sg_id      = aws_security_group.custom.id

  primary_nic_sgs   = concat(local.selected_sgs_id, [local.custom_sg_id])
}

# Create an EC2 instance; AWS creates its primary NIC in the subnet.
# A public IP can only be auto-assigned when the instance creates the primary NIC,
# so no pre-created aws_network_interface is used here.

# First-boot setup (runs as root via cloud-init). Amazon Linux 2023 tooling:
# useradd/groupadd (not adduser/addgroup), wheel is not used; sudo-nopw group gets passwordless sudo.
locals {
  user_setup_script = <<-EOF
    #!/bin/bash
    set -euxo pipefail
    # Basic tools. cat and more already ship with the base image.
    dnf install -y nano vim-enhanced less
    # Minimal images (floci) may not ship sudo or /etc/sudoers.d; the sudoers files below need both.
    dnf install -y sudo
    install -d -m 750 /etc/sudoers.d
    # ec2-user: the AMI already creates it on AWS; floci has no ec2-user, so create it there.
    id -u ec2-user >/dev/null 2>&1 || useradd -m ec2-user
    getent group sudo-nopw >/dev/null || groupadd sudo-nopw
    echo '%sudo-nopw ALL=(ALL:ALL) NOPASSWD: ALL' > /etc/sudoers.d/sudo-nopw
    echo 'saanvi ALL=(ALL) NOPASSWD: /sbin/shutdown, /sbin/poweroff, /sbin/reboot' > /etc/sudoers.d/shutdown
    chmod 440 /etc/sudoers.d/sudo-nopw /etc/sudoers.d/shutdown
    visudo -cf /etc/sudoers.d/sudo-nopw
    visudo -cf /etc/sudoers.d/shutdown
    usermod -aG sudo-nopw ec2-user
    install -d -m 700 -o ec2-user -g ec2-user /home/ec2-user/.ssh
    # Seed SSH keys only when ec2-user has none, so AWS keeps the key pair from key_name.
    # On floci, root's keys are copied. On AWS, root's authorized_keys has a forced command, so it is never used there.
    if [ ! -s /home/ec2-user/.ssh/authorized_keys ] && [ -s /root/.ssh/authorized_keys ]; then
      install -m 600 -o ec2-user -g ec2-user /root/.ssh/authorized_keys /home/ec2-user/.ssh/authorized_keys
    fi
    ${local.ec2_user_password_script}
  EOF

  # Password is base64-encoded in the script (no shell quoting issues), and tracing is off
  # while it is set so it does not appear in cloud-init logs.
  ec2_user_password_script = var.ansible_password == null ? "" : <<-EOT
    set +x
    echo "ec2-user:$(echo '${base64encode(var.ansible_password)}' | base64 -d)" | chpasswd
    set -x
  EOT

  instance_user_data = join("\n", compact([local.user_setup_script, var.user_data]))
}

resource "aws_instance" "main" {
  ami                         = var.ami
  instance_type               = var.instance_type
  key_name                    = var.ssh_key_name
  subnet_id                   = local.subnet_id
  vpc_security_group_ids      = local.primary_nic_sgs
  associate_public_ip_address = local.get_public_ip

  # Gives the instance temporary credentials for the role via IMDS; no access keys on the box.
  iam_instance_profile = var.iam_instance_profile

  root_block_device {
    volume_size = 8
    volume_type = "gp3"
  }

  # user_data runs only on first boot; replace the instance when it changes so it re-runs
  user_data                   = local.instance_user_data
  user_data_replace_on_change = true

  # Waits until AWS reports "2/2 checks passed"
  provisioner "local-exec" {
    # Retry only while the instance is not visible yet (InvalidInstanceID): floci returns
    # InvalidInstanceID.Malformed for a just-created instance. Any other failure fails immediately.
    # Hard deadline: 300 seconds in total (AWS only). Each wait call is also capped by the time left.
    command = <<-EOT
      if [ "${var.wait_for_status_checks}" != "true" ]; then
        echo "status-check wait disabled for ${self.id}" >&2
        exit 0
      fi
      end=$(( $(date +%s) + 300 ))
      while :; do
        left=$(( end - $(date +%s) ))
        [ "$left" -gt 0 ] || { echo "instance ${self.id} did not pass status checks within 300s" >&2; exit 1; }
        out=$(timeout "$left" aws ec2 wait instance-status-ok --instance-ids ${self.id} 2>&1) && { echo "$out"; exit 0; }
        echo "$out" | grep -q 'InvalidInstanceID' || { echo "aws ec2 wait failed for ${self.id}: $out" >&2; exit 1; }
        echo "instance ${self.id} not visible yet, retrying in 10s. AWS said: $out" >&2
        sleep 10
      done
    EOT
  }

  # Floci only: fail the apply if the instance's SSH port (22) is not reachable within 180s.
  # bash is needed for /dev/tcp; timeout enforces the deadline.
  provisioner "local-exec" {
    command = <<-EOT
      if [ "${var.ssh_port_check}" != "true" ]; then
        exit 0
      fi
      timeout 180 bash -c 'until (exec 3<>/dev/tcp/"$1"/22) 2>/dev/null; do echo "waiting for ssh on $1:22" >&2; sleep 5; done; echo "ssh port 22 open on $1"' _ ${self.private_ip} || { echo "ssh port 22 not reachable on ${self.private_ip} within 180s" >&2; exit 1; }
    EOT
  }

  tags = {
    Name = var.instance_name
    Owner = var.owner
  }
}

