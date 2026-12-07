# Terraform-Learning
Video course - `Master TERRAFORM in ONE VIDEO with AWS | DevOps For Beginners [HINDI] | MPrashant`

Terraform is an open-source `infrastructure as code (IaC)` tool.

> [!NOTE]
> Following settings has been enabled to remove AI Inline Code Suggestions for learning purpose
> `Github Copilot: Toggle (Enable/Disable) Inline Suggestions`

# What is IaC?

IaC allows you to build, change, and manage your infrastruture in a safe,
consistent, and repeatable way by defining resource configurations that
you can version, reuse, and share.

# Terraform Workflow

```text
  [1] Scope:       Identify the infrastructure for your project
        |
        v
  [2] Author:      Write configuration to define your infrastructure
        |
        v
  [3] Initialize:  Install the required Terraform providers
        |
        v
  [4] Plan:        Preview the changes Terraform will make
        |
        v
  [5] Apply:       Make the changes to your infrastructure
```

Typical commands for the workflow:

```bash
terraform init     # Initialize: install providers
terraform plan     # Plan: preview changes
terraform validate # Validate: check config
terraform apply    # Apply: make the changes
```

# State Management

The state file (`terraform.tfstate`) maintains a detailed record of the 
current state of managed resources.

This state file can be stored locally or remotely, with remote storage options 
enabling collaboration by sharing the state across teams and environments.

Common state commands:

```bash
terraform state list                              # List all resources in the state
terraform state show <resource_address>           # Show details of a specific resource
terraform state mv <source_address> <destination_address>  # Move a resource to a different address
terraform state rm <resource_address>             # Remove a resource from the state
terraform state pull                              # Pull the current state
terraform state push <state_file>                 # Push a local state file to the remote backend
terraform state                                   # List all state commands
```

## Importing Existing Resources

`terraform import` brings a resource that already exists in your cloud account under Terraform management by adding it to the state. It does not generate configuration, so you must write a matching `resource` block first.

```bash
# 1. Write an empty-ish resource block, e.g. resource "aws_s3_bucket" "main" {}
# 2. Import it by its provider-specific ID (for an S3 bucket, the bucket name)
terraform import aws_s3_bucket.main backups--ajaydwivedi
terraform state list
terraform state show aws_s3_bucket.main

# 3. Run plan and adjust the config until it shows no changes
terraform plan
```

Terraform 1.5+ can also import declaratively with an `import` block, which can be reviewed in a plan:

```hcl
import {
  to = aws_s3_bucket.main
  id = "backups--ajaydwivedi"
}
```

```bash
terraform plan -generate-config-out=generated.tf   # optionally draft the resource config
terraform apply
```

# Terraform Variables

Terraform reads input variable values from several sources. When the same
variable is set in more than one place, the later (higher-precedence) source wins.

From lowest to highest precedence:

1. **Environment variables**: `export TF_VAR_<name>=value`
2. **`terraform.tfvars`**: loaded automatically
3. **`*.auto.tfvars`**: loaded automatically, in alphabetical order
4. **`-var` and `-var-file`**: passed on the command line, highest precedence

```bash
export TF_VAR_root_volume_config='{v_size=15, v_type="gp2"}'  # 1. environment
terraform plan                                                # 2-3. tfvars files
terraform plan -var-file="prod.tfvars" -var="instance_type=t3.micro"  # 4. CLI
terraform plan -var='root_volume_config={v_size=15, v_type="gp2"}'  # 4. CLI
```

# AWS Login

```bash
aws sso login
```




