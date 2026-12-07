# Validates the security posture of an existing S3 bucket.
# Everything here is read-only against AWS. The only resource created is a
# local terraform_data "gate" that exists to hold the preconditions.

data "aws_s3_bucket" "target" {
  bucket = var.bucket_name
}

data "external" "s3_probe" {
  program = ["python3", "${path.module}/scripts/s3_security_probe.py"]
  query = {
    bucket = var.bucket_name
    region = var.region
  }
}

locals {
  probe = data.external.s3_probe.result
}

# ---- Blocking validations: a failed precondition fails `terraform plan` ----
resource "terraform_data" "gate" {
  input = data.aws_s3_bucket.target.arn

  lifecycle {
    precondition {
      condition     = local.probe.pab_all_blocked == "true" || var.expect_public_website
      error_message = "Block Public Access is not fully enabled on ${var.bucket_name} (all four settings must be true)."
    }

    precondition {
      condition     = local.probe.policy_is_public == "false" || var.expect_public_website
      error_message = "AWS reports the bucket policy makes ${var.bucket_name} public (PolicyStatus.IsPublic = true)."
    }

    precondition {
      condition     = local.probe.public_policy_statements == "0" || var.expect_public_website
      error_message = "${var.bucket_name} has ${local.probe.public_policy_statements} Allow statement(s) for Principal \"*\" with no Condition."
    }

    precondition {
      condition     = local.probe.public_acl_grants == "0"
      error_message = "${var.bucket_name} has ${local.probe.public_acl_grants} ACL grant(s) to AllUsers/AuthenticatedUsers."
    }

    precondition {
      condition     = local.probe.encryption != "none"
      error_message = "${var.bucket_name} has no default encryption configured."
    }
  }
}

# ---- Advisory checks: reported as warnings, never fail the plan ----
check "versioning_enabled" {
  assert {
    condition     = local.probe.versioning == "Enabled"
    error_message = "Versioning is ${local.probe.versioning} on ${var.bucket_name}. Enable it to recover overwritten or deleted objects."
  }
}

check "access_logging_enabled" {
  assert {
    condition     = local.probe.access_logging == "true"
    error_message = "Server access logging is off for ${var.bucket_name}."
  }
}

check "acls_disabled" {
  assert {
    condition     = local.probe.ownership == "BucketOwnerEnforced"
    error_message = "Object ownership is ${local.probe.ownership} on ${var.bucket_name}. BucketOwnerEnforced disables ACLs and is the recommended setting."
  }
}

check "kms_encryption" {
  assert {
    condition     = local.probe.encryption == "aws:kms"
    error_message = "Default encryption is ${local.probe.encryption}. SSE-KMS gives key-level audit and access control; SSE-S3 is acceptable for learning."
  }
}
