# Terraform-Learning
Video course - `Master TERRAFORM in ONE VIDEO with AWS | DevOps For Beginners [HINDI] | MPrashant`

Terraform is an open-source `infrastructure as code (IaC)` tool.

## Terraform with Floci

https://floci.io/floci/getting-started/terraform/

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


# to replace only a particular state
cd ./envs/floci/ # for floci
terraform state list
terraform apply -replace='module.ec2.aws_instance.main'
terraform apply -replace='terraform_data.ssh_key_floci[0]'
```

## Importing Existing Resources

`terraform import` brings a resource that already exists in your cloud account under Terraform management by adding it to the state. It does not generate configuration, so you must write a matching `resource` block first.

```bash
# 1. Write an empty-ish resource block, e.g. resource "aws_s3_bucket" "main" {}
# 2. Import it by its provider-specific ID (for an S3 bucket, the bucket name)
terraform import aws_s3_bucket.main backups--ajaydwivedi

# Repeat once per entry in local.prefixes (single quotes protect brackets in Bash)
terraform import 'aws_s3_object.folders["<prefix>"]' "<bucket-name>/<prefix>"

# Single object import
terraform import aws_s3_object.photograph "<bucket-name>/personal/photograph.png"


# Get security group and import it
terraform import 'module.ec2.aws_security_group.custom[0]' sg-aeaefe9b6f5cff963


# get security rules
aws ec2 describe-security-group-rules \
  --filters Name=group-id,Values=sg-aeaefe9b6f5cff963 \
  --query "SecurityGroupRules[?!IsEgress].{RuleID:SecurityGroupRuleId,Port:FromPort,CIDR:CidrIpv4}" \
  --output table

terraform import 'module.ec2.aws_vpc_security_group_ingress_rule.custom["0.0.0.0/0_postgres"]' <sgr-id-for-5432>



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

## Workspaces

Workspaces let one configuration keep several independent state files, for example `dev`, `staging` and `prod`. Every configuration starts in the `default` workspace.

```bash
terraform workspace show                 # Show the current workspace
terraform workspace list                 # List workspaces (* marks the current one)
terraform workspace new dev              # Create a workspace and switch to it
terraform workspace select dev           # Switch to an existing workspace
terraform workspace select -or-create prod  # Switch, creating the workspace if needed
terraform workspace delete dev           # Delete an empty workspace
terraform workspace delete -force staging  # Delete even if it still tracks resources
```

Deleting a workspace does not destroy its resources. Run `terraform destroy` in the workspace first, or `-force` will make Terraform forget them. Terraform refuses to delete a workspace that still tracks resources unless you pass `-force`.

Use `terraform.workspace` in your configuration to vary settings per environment:

```hcl
locals {
  instance_type = terraform.workspace == "prod" ? "t3.medium" : "t3.micro"
}
```

Notes:

- With the local backend, the `default` workspace keeps its state in `terraform.tfstate`. Other workspaces keep theirs in `terraform.tfstate.d/<workspace>/terraform.tfstate`. The `*.tfstate` rules in `.gitignore` cover both.
- With a remote backend such as S3, each workspace's state is stored under its own key.
- Workspaces share the same code and provider configuration. For environments that need different accounts or strict isolation, use separate directories or backends instead.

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

# Generic Helping Commands

#### Find files with specifc keyword

```bash
# Find files with specifc keyword
grep -A 5 -ir 'resource "aws_s3_bucket" ' ../../
```

#### Replace a keyword in all files

```bash
OLD_TEXT='standalone-pg-on-ec2'
NEW_TEXT='elb-n-asg'

grep -rn --exclude-dir={.git,.terraform} "$OLD_TEXT" .
find . -type f -not -path '*/.git/*' -exec sed -i "s/$OLD_TEXT$/$NEW_TEXT/g" {} +
```

#### Rename matching files and folders (Works on Linux & macOS)

```bash
OLD_TEXT='standalone-pg-on-ec2'
NEW_TEXT='elb-n-asg'

find . -depth -not -path '*/.git/*' -not -path '*/.terraform/*' -name "*$OLD_TEXT*" -exec bash -c '
  for path; do
    dir=$(dirname "$path")
    base=$(basename "$path")
    mv -v "$path" "$dir/${base//$1/$2}"
  done
' _ "$OLD_TEXT" "$NEW_TEXT" {} +
```

#### Remove the aws resources using cli

```bash
# Unattached ENI (status "available", no instance)
aws ec2 delete-network-interface --network-interface-id eni-758ad53e4dc302d6d

# Orphaned security group (only referenced by the terminated instance)
aws ec2 delete-security-group --group-id sg-c2513fca371acd263

```


