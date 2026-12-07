variable "bucket_name" {
  description = "Name of the S3 bucket to validate."
  type        = string
  default     = "backups--ajaydwivedi"
}

variable "region" {
  description = "Region the bucket lives in."
  type        = string
  default     = "ap-south-1"
}

variable "expect_public_website" {
  description = "Set true for a bucket that is intentionally public (static website). Relaxes the public-access checks only; ACL and encryption checks still apply."
  type        = bool
  default     = false
}
