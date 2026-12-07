# Create an EC2 instance
resource "aws_instance" "nginxserver" {
  ami           = "ami-0593d733c2fc5bd2e" # Amazon Linux 2 AMI
  instance_type = "t2.micro"
  key_name      = var.ssh_key
  subnet_id = aws_subnet.public-subnet-az1.id
  # This introduces implicit dependency
  vpc_security_group_ids = [aws_security_group.nginx-sg.id]
  associate_public_ip_address = true

  # add explicit dependency
  depends_on = [ aws_security_group.nginx-sg ]

  user_data = <<-EOF
    #!/bin/bash
    sudo yum install nginx -y
    sudo systemctl enable --now nginx
  EOF

  # provisioner "local-exec" {
  #   command = "aws ec2 wait instance-status-ok --instance-ids ${self.id} --region ap-south-1"
  # }

  # Waits until AWS reports "2/2 checks passed"
  provisioner "local-exec" {
    command = "aws ec2 wait instance-status-ok --instance-ids ${self.id} --region ${var.region}"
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
    Name = "NginxServer"
  }
}

