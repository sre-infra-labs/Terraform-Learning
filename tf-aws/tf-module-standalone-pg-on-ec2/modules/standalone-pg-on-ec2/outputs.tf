output "ec2_details" {
  value = {
    ec2_instance = aws_instance.main
    vpc_id = data.aws_vpc.selected.id
    subnets = [local.private_subnet_id, local.public_subnet_id]
    private_sgs_id = local.private_sgs_id
    private_sgs = data.aws_security_group.private
  }
}



