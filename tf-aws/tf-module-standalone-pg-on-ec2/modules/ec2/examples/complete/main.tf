provider "aws" {
  region = "ap-south-1"
}

module "ec2" {
  source = "../../"

  instance_name = "my-postgres"
  ami           = "ami-0593d733c2fc5bd2e" # check: must be Amazon Linux 2023 for this region
  instance_type = "t2.micro"
  ssh_key_name  = "ssh-key"
  vpc           = "my-vpc"
  vpc_subnet    = "public-subnet-az1"
  owner         = "dba@example.com"

  ports_to_open = {
    "0.0.0.0/0" = {
      postgres = "tcp/5432"
      ssh      = "tcp/22"
    }
  }
}
