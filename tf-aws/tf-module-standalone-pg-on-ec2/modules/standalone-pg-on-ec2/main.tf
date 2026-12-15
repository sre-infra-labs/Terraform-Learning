# get vpc id
data "aws_vpc" "selected" {
  filter {
    name = "tag:Name"
    values = [var.vpc]
  }
}

# extract subnet name
locals {
  private_subnet_name = [for s in var.vpc_subnets : s if startswith(lower(s), "private")][0]
  public_subnet_name = [for s in var.vpc_subnets : s if startswith(lower(s), "public")][0]
}

# get private subnet
data "aws_subnets" "private" {
  filter {
    name = "vpc-id"
    values = [data.aws_vpc.selected.id]
  }

  filter {
    name = "tag:Name"
    values = ["private-subnet-az1"]
  }
}

# get public subnet
data "aws_subnets" "public" {
  filter {
    name = "vpc-id"
    values = [data.aws_vpc.selected.id]
  }

  filter {
    name = "tag:Name"
    values = ["public-subnet-az1"]
  }
}

# extract subnet ids
locals {
  private_subnet_id = data.aws_subnets.private.ids[0]
  public_subnet_id = data.aws_subnets.public.ids[0]
}

# Create an EC2 instance with private nic
resource "aws_instance" "main" {
  ami           = var.ami
  instance_type = var.instance_type
  key_name      = var.ssh_key_name

  # add private subnet
  subnet_id     = local.private_subnet_id

  # This introduces implicit dependency
  # vpc_security_group_ids = [aws_security_group.nginx-sg.id]
  # associate_public_ip_address = true

  # # add explicit dependency
  # depends_on = [ aws_security_group.nginx-sg ]

  # user_data = <<-EOF
  #   #!/bin/bash
  #   sudo yum install nginx -y
  #   sudo systemctl enable --now nginx
  # EOF

  # provisioner "local-exec" {
  #   command = "aws ec2 wait instance-status-ok --instance-ids ${self.id} --region ap-south-1"
  # }

  # Waits until AWS reports "2/2 checks passed"
  provisioner "local-exec" {
    # command = "aws ec2 wait instance-status-ok --instance-ids ${self.id} --region ${var.region}"
    command = "aws ec2 wait instance-status-ok --instance-ids ${self.id}"
  }

  # # Blocks Terraform until cloud-init (user_data) finishes
  # provisioner "remote-exec" {
  #   inline = [
  #     "cloud-init status --wait > /dev/null"
  #   ]

  #   connection {
  #     type        = "ssh"
  #     user        = "ec2-user" # Use "ubuntu" for Ubuntu AMIs
  #     private_key = file("~/.ssh/${var.ssh_key}.pem")
  #     host        = self.public_ip
  #   }
  # }


  tags = {
    Name = var.instance_name
    Owner = var.owner
  }
}

# get private security groups
data "aws_security_group" "private" {
  for_each = toset(var.private_sgs)

  vpc_id = data.aws_vpc.selected.id
  name   = each.value
}

# get public security groups
data "aws_security_group" "public" {
  for_each = toset(var.public_sgs)

  vpc_id = data.aws_vpc.selected.id
  name   = each.value
}

# extract sg ids
locals {
  instance_id     = aws_instance.main.id
  private_nic_id  = aws_instance.main.primary_network_interface_id
  private_sgs_id  = [for sg_key, sg_value in data.aws_security_group.private: sg_value.id]
  public_sgs_id   = [for sg_key, sg_value in data.aws_security_group.public: sg_value.id]
}

# attach sgs to private subnet
resource "aws_network_interface_sg_attachment" "private" {
  for_each = data.aws_security_group.private

  security_group_id    = each.value.id
  network_interface_id = local.private_nic_id
}


# create public nic
resource "aws_network_interface" "public" {
  subnet_id = local.public_subnet_id
}

# add public nic to instance
resource "aws_network_interface_attachment" "public" {
  instance_id          = local.instance_id
  network_interface_id = aws_network_interface.public.id
  device_index         = 1
}

# attach sgs to public subnet
resource "aws_network_interface_sg_attachment" "public" {
  for_each = data.aws_security_group.public

  security_group_id    = each.value.id
  network_interface_id = aws_network_interface.public.id
}




