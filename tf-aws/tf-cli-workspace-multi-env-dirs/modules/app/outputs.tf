output "bucket_name" {
  description = "Name of the application bucket."
  value       = aws_s3_bucket.app.id
}

output "bucket_arn" {
  description = "ARN of the application bucket."
  value       = aws_s3_bucket.app.arn
}
