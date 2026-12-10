# STEP 6b - the DB "VIP" in AWS: an INTERNAL Network Load Balancer in the private subnets.
# Port 5432 is forwarded only to the node that Patroni reports as Leader.
# Patroni REST: GET /primary returns 200 only on the leader, so the health check picks the leader.
# Used by: the Node.js app (writes) and the DR standby cluster (standby_cluster.host).

terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

# Internal NLB across the private subnets (one per AZ)
resource "aws_lb" "writer" {
  # TODO: name (max 32 chars), internal = true, load_balancer_type = "network"
  # TODO: subnets = var.subnet_ids
  # TODO: enable_cross_zone_load_balancing = true
  # TODO: tags
}

# Target group: the DB nodes, forwarded on 5432, health-checked on Patroni REST 8008 path /primary
resource "aws_lb_target_group" "writer" {
  # TODO: name, port = var.db_port, protocol = "TCP", vpc_id = var.vpc_id, target_type = "instance"
  # TODO: health_check {
  #         protocol            = "HTTP"
  #         port                = tostring(var.health_port)   # 8008
  #         path                = "/primary"
  #         matcher             = "200"
  #         interval            = 10
  #         healthy_threshold   = 2
  #         unhealthy_threshold = 2
  #       }
  # TODO: tags
}

# One attachment per DB node instance
resource "aws_lb_target_group_attachment" "writer" {
  count = length(var.target_instance_ids)

  # TODO: target_group_arn = aws_lb_target_group.writer.arn
  # TODO: target_id       = var.target_instance_ids[count.index]
  # TODO: port            = var.db_port
}

# Listener: TCP 5432 -> writer target group
resource "aws_lb_listener" "writer" {
  # TODO: load_balancer_arn = aws_lb.writer.arn
  # TODO: port = var.db_port, protocol = "TCP"
  # TODO: default_action { type = "forward", target_group_arn = aws_lb_target_group.writer.arn }
}
