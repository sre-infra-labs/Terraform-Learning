# STEP 7b - Node.js app tier: internet-facing ALB in the public subnets, in front of app nodes.
# Each app node has TWO ENIs:
#   device 0 = public subnet  (ALB traffic and internet egress; default route stays here)
#   device 1 = private subnet (database traffic to the writer NLB)
# Inbound SSH is not needed: use SSM Session Manager or EC2 Instance Connect.

terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

locals {
  # TODO: node_count = length(var.app_nodes)
  # TODO: az_index   = [for n in var.app_nodes : index(var.azs, n.az)]
}

# Image for the app nodes (same OS as the DB nodes is fine)
data "aws_ami" "app_os" {
  # TODO: most_recent = true, owners, filter { ... }
}

# ALB security group: HTTP from the allowed client CIDR, egress to the app port
resource "aws_security_group" "alb" {
  # TODO: name, vpc_id = var.vpc_id
  # TODO: ingress 80/tcp from var.alb_allowed_cidr
  # TODO: egress  var.app_port to var.vpc_cidr
  # TODO: tags
}

# App node security group: app port only from the ALB, SSH from inside the VPC (EIC endpoint)
resource "aws_security_group" "app" {
  # TODO: name, vpc_id = var.vpc_id
  # TODO: ingress var.app_port/tcp from aws_security_group.alb.id   (security group reference)
  # TODO: ingress 22/tcp from var.vpc_cidr
  # TODO: egress all   (npm, DB via NLB, etc.)
  # TODO: tags
}

# IAM for app nodes: SSM access, so you can open a shell or port-forward without SSH
resource "aws_iam_role" "app" {
  # TODO: name, assume_role_policy for ec2.amazonaws.com
}

resource "aws_iam_role_policy_attachment" "app_ssm" {
  # TODO: role = aws_iam_role.app.name
  # TODO: policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "app" {
  # TODO: name, role = aws_iam_role.app.name
}

# Application load balancer in the public subnets
resource "aws_lb" "app" {
  # TODO: name, internal = false, load_balancer_type = "application"
  # TODO: subnets = var.public_subnet_ids, security_groups = [aws_security_group.alb.id]
  # TODO: tags
}

resource "aws_lb_target_group" "app" {
  # TODO: name, port = var.app_port, protocol = "HTTP", vpc_id = var.vpc_id, target_type = "instance"
  # TODO: health_check { path = "/health", matcher = "200", interval = 15 }
  # TODO: tags
}

# Targets are the app instances (registered through their device-0 / public ENI)
resource "aws_lb_target_group_attachment" "app" {
  count = local.node_count

  # TODO: target_group_arn = aws_lb_target_group.app.arn
  # TODO: target_id        = aws_instance.app[count.index].id
  # TODO: port             = var.app_port
}

resource "aws_lb_listener" "app" {
  # TODO: load_balancer_arn = aws_lb.app.arn, port = 80, protocol = "HTTP"
  # TODO: default_action { type = "forward", target_group_arn = aws_lb_target_group.app.arn }
}

# Public ENI (device 0) - one per app node, in the node's AZ
resource "aws_network_interface" "app_public" {
  count = local.node_count

  # TODO: subnet_id       = var.public_subnet_ids[local.az_index[count.index]]
  # TODO: security_groups = [aws_security_group.app.id]
  # TODO: tags
}

# Private ENI (device 1) - one per app node, in the same AZ, to reach the DB writer NLB
resource "aws_network_interface" "app_private" {
  count = local.node_count

  # TODO: subnet_id       = var.private_subnet_ids[local.az_index[count.index]]
  # TODO: security_groups = [aws_security_group.app.id]
  # TODO: tags
}

# Elastic IP on the public ENI: stable address for outbound NAT-less internet and for debugging
resource "aws_eip" "app" {
  count = local.node_count

  # TODO: domain = "vpc", network_interface = aws_network_interface.app_public[count.index].id
  # TODO: tags
}

# The Node.js app nodes
resource "aws_instance" "app" {
  count = local.node_count

  # TODO: ami = data.aws_ami.app_os.id, instance_type = var.instance_type
  # TODO: availability_zone    = var.azs[local.az_index[count.index]]
  # TODO: iam_instance_profile = aws_iam_instance_profile.app.name
  # TODO: network_interface { network_interface_id = aws_network_interface.app_public[count.index].id,  device_index = 0 }
  # TODO: network_interface { network_interface_id = aws_network_interface.app_private[count.index].id, device_index = 1 }
  # TODO: user_data = templatefile("${path.module}/templates/bootstrap.sh.tpl", {
  #         app_name    = var.app_nodes[count.index].name
  #         app_port    = var.app_port
  #         app_env     = templatefile("${path.module}/templates/app.env.tpl", { db_host, db_port, db_name, db_user, db_password, app_port })
  #       })
  # TODO: user_data_replace_on_change = false
  # TODO: tags = { Name = var.app_nodes[count.index].name }
}
