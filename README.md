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




