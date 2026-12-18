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

output "security_groups_for_vpc_network" {
  value = {
    webserver-vpc = {
      sg_id = aws_security_group.webserver-vpc.id
      ports = ["tcp/80","tcp/443","tcp/8080"]
    },
    ssh-vpc = {
      sg_id = aws_security_group.ssh-vpc.id
      ports = ["tcp/22","tcp/9100","ICMP","output"]
    },
    postgres-vpc = {
      sg_id = aws_security_group.postgres-vpc.id
      ports = ["tcp/5432","tcp/9187"]
    },
    sqlserver-vpc = {
      sg_id = aws_security_group.sqlserver-vpc.id
      ports = ["tcp/1433","tcp/9182","tcp/9399"]
    },
    cockpit-vpc = {
      sg_id = aws_security_group.cockpit-vpc.id
      ports = ["tcp/9090"]
    }
  }
}

output "security_groups_for_all" {
  value = {
    webserver-all = {
      sg_id = aws_security_group.webserver-all.id
      ports = ["tcp/80","tcp/443","tcp/8080"]
    },
    ssh-all = {
      sg_id = aws_security_group.ssh-all.id
      ports = ["tcp/22","tcp/9100","ICMP","output"]
    },
    postgres-all = {
      sg_id = aws_security_group.postgres-all.id
      ports = ["tcp/5432","tcp/9187"]
    },
    sqlserver-all = {
      sg_id = aws_security_group.sqlserver-all.id
      ports = ["tcp/1433","tcp/9182","tcp/9399"]
    },
    cockpit-all = {
      sg_id = aws_security_group.cockpit-all.id
      ports = ["tcp/9090"]
    }
  }
}