# STEP 1 - remote state in floci S3 (same pattern as tf-ec2/provider.tf)
terraform {
  backend "s3" {
    bucket = "TODO_state_bucket"
    key    = "tf-multi-region-pg-cluster/terraform.tfstate"
    region = "ap-south-1"

    # TODO: copy these arguments from tf-ec2/provider.tf backend block:
    #   access_key, secret_key, skip_credentials_validation,
    #   skip_metadata_api_check, skip_requesting_account_id,
    #   skip_region_validation, use_path_style, use_lockfile, encrypt

    # TODO: endpoints = { s3 = ..., sts = ..., iam = ... }   (all -> floci endpoint)
  }
}
