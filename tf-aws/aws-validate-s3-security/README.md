# aws-validate-s3-security

Terraform configuration that validates the security posture of an **existing** S3 bucket. It only reads from AWS. The only thing it creates is a local `terraform_data` resource that holds the preconditions.

## Prerequisites

- Terraform >= 1.5.0
- AWS CLI configured with credentials that can call `s3:GetBucketPolicy`, `s3:GetBucketPolicyStatus`, `s3:GetBucketAcl`, `s3:GetEncryptionConfiguration`, `s3:GetBucketOwnershipControls`, `s3:GetBucketVersioning`, `s3:GetBucketLogging`, `s3:GetBucketPublicAccessBlock` and `s3:GetBucketLocation` (or the equivalent read access)
- Python 3 (used by the probe script)

## Usage

```bash
cd tf-aws/aws-validate-s3-security
terraform init
terraform plan
```

Validate a different bucket or region:

```bash
terraform plan -var="bucket_name=my-bucket" -var="region=us-east-1"
```

For an intentionally public static website, relax the public-access checks:

```bash
terraform plan -var="bucket_name=mywebapp-bucket" -var="expect_public_website=true"
```

## Variables

| Name | Default | Description |
|---|---|---|
| `bucket_name` | `backups--ajaydwivedi` | Bucket to validate. |
| `region` | `ap-south-1` | Region the bucket lives in. |
| `expect_public_website` | `false` | Set `true` for an intentionally public bucket. Relaxes only the public-access checks; ACL and encryption checks still apply. |

## What it checks

### Blocking checks (preconditions)

A failed precondition fails `terraform plan`.

1. **Block Public Access**: all four settings (`BlockPublicAcls`, `IgnorePublicAcls`, `BlockPublicPolicy`, `RestrictPublicBuckets`) are `true`.
2. **Policy status**: AWS's own verdict (`PolicyStatus.IsPublic`) is `false`.
3. **Public policy statements**: no `Allow` statement grants `Principal: "*"` without a `Condition`.
4. **Public ACL grants**: no ACL grants to `AllUsers` or `AuthenticatedUsers`.
5. **Default encryption**: server-side encryption is configured.

### Advisory checks (warnings)

These appear as warnings and never fail the plan.

- **Versioning** is enabled, so overwritten or deleted objects can be recovered.
- **Server access logging** is on.
- **Object ownership** is `BucketOwnerEnforced`, which disables ACLs.
- **Encryption** uses KMS (`aws:kms`) rather than S3-managed keys (`AES256`).

## How it works

- `data "aws_s3_bucket"` confirms the bucket exists.
- The provider has no data sources for Block Public Access, encryption, versioning, logging, ACLs or ownership. `data "external"` runs `scripts/s3_security_probe.py` to read those settings with `aws s3api get-*` calls.
- `locals` and `check`/`precondition` blocks in `main.tf` apply the rules to the probe output.
- `outputs.tf` exposes the raw findings as `security_report`.

## Files

| File | Purpose |
|---|---|
| `versions.tf` | Terraform and provider versions, AWS provider configuration |
| `variables.tf` | Input variables |
| `main.tf` | Data sources, preconditions and advisory checks |
| `outputs.tf` | Bucket name, raw findings, validation note |
| `scripts/s3_security_probe.py` | Read-only probe for settings without a Terraform data source |

## Results on `backups--ajaydwivedi`

- Passed: Block Public Access fully on, no public policy, no public ACL grants, default encryption (AES256).
- Warnings: versioning disabled, access logging off, encryption is SSE-S3 rather than KMS.

## Limitations

- **Failure path not tested live.** No bucket in the test account is public, so the blocking preconditions were checked against a stubbed `aws` CLI that reports a public bucket. They were not exercised against a real public bucket.
- **Bucket level only.** It does not check individual objects, the account-level Block Public Access setting, or IAM policies.
- **`validation_passed` is hard-coded to `true`.** It only appears when the plan succeeds, so it is a note rather than a real test result.
- **Local artifacts.** Running `init` creates a `.terraform/` directory and `.terraform.lock.hcl`. No state file is created unless you run `apply`.
