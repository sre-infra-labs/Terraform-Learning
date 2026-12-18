output "ec2_details" {
  description = "Details of the EC2 instance created by the module."
  value       = module.ec2.ec2_details
}
