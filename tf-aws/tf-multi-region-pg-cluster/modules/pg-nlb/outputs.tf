# STEP 6b - the "VIP" address that clients use

output "writer_dns_name" {
  description = "Use this as the DB host in the Node.js app (and as standby_cluster.host for DR)"
  # TODO: aws_lb.writer.dns_name
  value = null
}

output "writer_port" {
  # TODO: var.db_port
  value = null
}
