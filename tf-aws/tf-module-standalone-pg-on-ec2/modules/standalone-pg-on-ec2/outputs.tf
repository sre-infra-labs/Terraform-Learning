output "ec2_details" {
  value = {
    # ec2 = aws_instance.main
    ec2_instance = aws_instance.main.id
    vpc = data.aws_vpc.selected.id
    subnet = aws_instance.main.subnet_id
    sgs = local.primary_nic_sgs
    primary_nic = aws_instance.main.primary_network_interface_id
    private_ip = aws_instance.main.private_ip
    public_ip = aws_instance.main.public_ip
    root_block_device = {
      volume_id = aws_instance.main.root_block_device[0].volume_id
      volume_type = aws_instance.main.root_block_device[0].volume_type
      volume_size = aws_instance.main.root_block_device[0].volume_size
    }
    tags_all = aws_instance.main.tags_all
  }
}



