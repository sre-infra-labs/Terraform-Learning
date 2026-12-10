# STEP 6 - outputs of pg-cluster

output "node_names" {
  # TODO: local.node_names
  value = null
}

output "node_instance_ids" {
  # TODO: aws_instance.node[*].id   (used by pg-nlb targets and by SSM / EIC)
  value = null
}

output "node_private_ips" {
  # TODO: local.private_ips
  value = null
}
