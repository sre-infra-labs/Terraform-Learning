# STEP 7b - outputs of app-tier

output "alb_dns_name" {
  description = "Open http://<this> from your laptop"
  # TODO: aws_lb.app.dns_name
  value = null
}

output "app_instance_ids" {
  # TODO: aws_instance.app[*].id
  value = null
}

output "app_public_ips" {
  # TODO: aws_eip.app[*].public_ip
  value = null
}
