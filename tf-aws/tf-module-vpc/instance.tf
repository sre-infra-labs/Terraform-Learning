module "ec2_instance" {
  source  = "terraform-aws-modules/ec2-instance/aws"
  version = "6.4.1"

  name = "SampleServerModuled"

  ami           = "ami-0593d733c2fc5bd2e" # Amazon Linux 2 AMI
  instance_type = "t2.micro"
  key_name      = "mumbai-key"
  vpc_security_group_ids = [module.vpc.default_security_group_id]
  subnet_id     = module.vpc.public_subnets[0]

  tags = {
    Name   = "SampleServerModuled"
    Environment = "dev"
  }
}



