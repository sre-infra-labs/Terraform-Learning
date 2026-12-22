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

# Basic Terraform Concepts

| Term          | Meaning                                                                                                 | Example                                                   |
| ------------- | ------------------------------------------------------------------------------------------------------- | --------------------------------------------------------- |
| Configuration | The `.tf` files that describe the infrastructure you want                                               | `root-main.tf`, `provider.tf`                             |
| Provider      | A plugin that talks to an API (AWS, Azure, GCP, Kubernetes, ...). Installed by `terraform init`         | `provider "aws" { region = "ap-south-1" }`                |
| Resource      | A piece of infrastructure Terraform creates and manages                                                 | `resource "aws_s3_bucket" "main" { ... }`                 |
| Data source   | A read-only lookup of something that already exists                                                     | `data "aws_vpc" "selected" { ... }`                       |
| Variable      | An input value that makes a configuration reusable                                                      | `variable "instance_type" { type = string }`              |
| Local         | A named expression used inside a configuration (not an input)                                           | `locals { ec2_public_ip = ... }`                          |
| Output        | A value printed after apply and readable by other configurations                                        | `output "ec2_details" { value = ... }`                    |
| Module        | A reusable group of resources, called from another configuration                                        | `module "ec2" { source = "../../modules/ec2" }`           |
| Provisioner   | An action run on a resource at create or destroy time (for example `local-exec`)                        | `provisioner "local-exec" { command = "..." }`            |
| Lifecycle     | Per-resource rules: `precondition` / `postcondition` checks, `prevent_destroy`, `create_before_destroy` | `lifecycle { precondition { ... } }`                      |
| State         | Terraform's record of what it created, mapping configuration to real IDs (`terraform.tfstate`)          | `terraform state list`                                    |
| Backend       | Where state is stored: local disk, or remote such as S3 with locking                                    | `backend "s3" { bucket = "..." }`                         |
| Plan          | A preview of the create, change, and destroy actions Terraform would take                               | `terraform plan`                                          |
| Apply         | Carries out the plan and updates the state                                                              | `terraform apply`                                         |
| Drift         | A difference between real infrastructure and the state, caused by changes made outside Terraform        | A console edit, or an emulator that lost a resource       |
| Replace       | Destroy and recreate one resource, forced by hand or by a changed argument                              | `terraform apply -replace='module.ec2.aws_instance.main'` |
| Import        | Bring an existing resource under Terraform management by recording it in state                          | `terraform import aws_s3_bucket.main <bucket-name>`       |
| Workspace     | Separate state files for the same configuration (for example `dev` and `prod`)                          | `terraform workspace select dev`                          |
| Registry      | The public catalog of providers and modules that `terraform init` downloads from                        | `hashicorp/aws`                                           |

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

## Drift Detection and Handling

Drift is a difference between what Terraform's state says exists and what really exists in the cloud (or emulator). It happens when someone changes or deletes a resource outside Terraform, or when the provider's view of a resource changes.

Terraform refreshes state from the real resources during `plan` and `apply`, so drift shows up as planned changes.

### Find drift

```bash
terraform plan                          # refresh + show every difference from the config
terraform plan -refresh-only            # show only differences between state and real resources
terraform plan -detailed-exitcode       # exit 0 = no changes, 2 = changes pending, 1 = error (for CI)
terraform state show <address>          # what state holds for one resource
terraform output                        # outputs from the last apply (can be stale)
```

Cross-check against the cloud CLI for the resource you care about:

```bash
aws ec2 describe-instances --instance-ids <id>
aws iam get-instance-profile --instance-profile-name <name> --query 'InstanceProfile.Roles[].RoleName'
```

Example from this project: Floci restarted and lost its IAM roles and policies, but the state for `tf-module-configure-after-rebuild` still listed them. The next `terraform plan` showed `aws_iam_role.pgbackrest` and `aws_iam_policy.pgbackrest_s3` as "will be created", which is drift found by refresh.

### Handle drift

Pick the option that matches what you want to keep:

| Goal                                                             | Command or change                                                                             |
| ---------------------------------------------------------------- | --------------------------------------------------------------------------------------------- |
| Put the real resource back to match the config                   | `terraform apply` (re-creates or updates the drifted resource)                                |
| Keep the real value and update the config to match               | Edit the `.tf` file to the real value, then `terraform plan` should show no changes           |
| Keep the real value in state only, with no config change         | `terraform apply -refresh-only`                                                               |
| Force one resource to be rebuilt                                 | `terraform apply -replace='<address>'` (destroys and recreates it)                            |
| Resource was deleted outside Terraform and you no longer want it | Remove its block from the config, then `terraform state rm <address>` if it is still in state |
| Resource exists in the cloud but not in state                    | Write the block, then `terraform import <address> <id>`                                       |
| Attribute changes on its own and should be ignored               | `lifecycle { ignore_changes = [tags] }` in the resource                                       |

Example: rebuild the EC2 instance without touching the IAM stack.

```bash
cd envs/floci
terraform state list
terraform apply -replace='module.ec2.aws_instance.main'
```

### Safety checklist

- Read the plan before you apply. `-replace` destroys the resource before it creates the new one.
- Back up state before manual state commands: `terraform state pull > backup-$(date +%F).tfstate`.
- `apply -refresh-only` updates only the state file. It does not change real infrastructure.
- `prevent_destroy = true` blocks accidental destroys of important resources.
- `precondition` blocks in `lifecycle` stop an apply when a value is wrong, as the `update_ansible_hosts` check does for loopback public IPs.

### Drift that Terraform cannot see

`local-exec` side effects are not tracked. The `hosts.yaml` file in this project is only rewritten when the `terraform_data.update_ansible_hosts` triggers change, so if the instance is rebuilt outside Terraform, `hosts.yaml` can be stale until the next apply that changes a trigger.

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


