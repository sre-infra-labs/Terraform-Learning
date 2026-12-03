output "instance_public_ip" {
  description = "The public IP address of the EC2 instance"
  value = aws_instance.nginxserver.public_ip
}

output "Output-Message" {
  value = "Static site http://${aws_instance.nginxserver.public_ip} is published using nginx server [${aws_instance.nginxserver.tags.Name}]."
}

