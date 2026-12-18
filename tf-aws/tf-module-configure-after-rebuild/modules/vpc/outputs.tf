# VPC
output "vpc_id" {
  value = aws_vpc.main.id
}

locals {
  # To format the subnet IDs which may be multiples in format of subnet_name = {id, az}
  public_subnet_output = {
    for key, config in local.public_subnet: key => {
      subnet_id = aws_subnet.public[key].id
      az = aws_subnet.public[key].availability_zone
    }
  }

  private_subnet_output = {
    for key, config in local.private_subnet: key => {
      subnet_id = aws_subnet.private[key].id
      az = aws_subnet.private[key].availability_zone
    }
  }

  db_subnet_groups_output = {
    for group in aws_db_subnet_group.public: group.name => {
      arn = group.arn
      description = group.description
      subnets = group.subnet_ids
    }
  }
}

# Subnet Details
output "public_subnets" {
  value = local.public_subnet_output
}
output "private_subnets" {
  value = local.private_subnet_output
}

# Subnet Groups
output "db_subnet_groups" {
  value = local.db_subnet_groups_output
}

output "security_groups" {
  value = {
    webserver = {
      sg_id = aws_security_group.webserver.id
      ports = ["tcp/80","tcp/443","tcp/8080"]
    },
    ssh = {
      sg_id = aws_security_group.ssh.id
      ports = ["tcp/22","tcp/9100","ICMP","output"]
    },
    postgres = {
      sg_id = aws_security_group.postgres.id
      ports = ["tcp/5432","tcp/9187"]
    },
    sqlserver = {
      sg_id = aws_security_group.sqlserver.id
      ports = ["tcp/1433","tcp/9182","tcp/9399"]
    },
    cockpit = {
      sg_id = aws_security_group.cockpit.id
      ports = ["tcp/9090"]
    }
  }
}
