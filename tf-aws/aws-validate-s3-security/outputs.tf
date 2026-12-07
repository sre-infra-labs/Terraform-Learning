output "bucket" {
  description = "Bucket that was validated."
  value       = var.bucket_name
}

output "security_report" {
  description = "Raw findings from the probe."
  value       = local.probe
}

output "validation_passed" {
  description = "True when every blocking precondition holds (plan would have failed otherwise)."
  value       = true
}
