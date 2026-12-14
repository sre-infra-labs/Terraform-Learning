# Look up the existing security groups in the default VPC
data "aws_vpc" "default" {
  default = true
}

data "aws_key_pair" "main" {
  include_public_key = true
}

output "aws_key_pair" {
  value = data.aws_key_pair.main
}

# Create an EC2 instance
resource "aws_instance" "my-web-server" {
  ami           = "ami-0593d733c2fc5bd2e" # Amazon Linux 2 AMI
  instance_type = "t2.micro"
  key_name      = data.aws_key_pair.main.key_name

  tags = {
    Name = "my-web-server"
    Owner = "ajay.dwivedi2007@gmail.com"
  }
}
