# terraform-aws-standalone-pg-on-ec2 (ec2 module)

## Overview

Creates one EC2 instance in an existing subnet of an existing VPC. Optionally creates a security group with custom ingress rules, attaches existing security groups, and runs first-boot setup through user data.

The module does not create the VPC, subnet, key pair, or existing security groups. It looks them up by name.

## Features

- Looks up the VPC by tag `Name`, the subnet by tag `Name`, and security groups by name in that VPC
- Creates a security group `<instance_name>-sg` for `ports_to_open`, with allow-all egress
- Attaches the custom security group and any `sgs` to the primary network interface
- Assigns a public IP when the subnet name contains "public"
- Runs cloud-init first-boot setup: installs `nano`, `vim-enhanced`, and `less`; creates `ec2-user` if it does not exist (floci); grants passwordless sudo to the `sudo-nopw` group; seeds SSH keys from `root` only when `ec2-user` has none
- Optionally sets a password for `ec2-user`
- Waits for the instance status check to pass before finishing

## Usage

See [examples/complete](examples/complete).

```terraform
module "ec2" {
  source = "path/to/modules/ec2"

  instance_name = "my-postgres"
  ami           = "ami-0593d733c2fc5bd2e"
  instance_type = "t2.micro"
  ssh_key_name  = "ssh-key"
  vpc           = "my-vpc"
  vpc_subnet    = "public-subnet-az1"
  owner         = "dba@example.com"

  ports_to_open = {
    "0.0.0.0/0" = {
      postgres = "tcp/5432"
      ssh      = "tcp/22"
    }
  }
}
```

## Inputs

| Name | Description | Type | Default | Required |
|---|---|---|---|---|
| `instance_name` | EC2 instance name; also prefixes the custom security group name. Must be at least 5 characters. | `string` | n/a | yes |
| `owner` | Owner email, applied as the `Owner` tag. Must be a valid email address. | `string` | n/a | yes |
| `ami` | AMI ID. See the note below. | `string` | `ami-0593d733c2fc5bd2e` | no |
| `instance_type` | EC2 instance type. Must be longer than 5 characters. | `string` | `t2.micro` | no |
| `ssh_key_name` | Existing EC2 key pair name | `string` | `ssh-key` | no |
| `vpc` | Name tag of the VPC | `string` | `my-vpc` | no |
| `vpc_subnet` | Name tag of the subnet. A name containing "public" gives the instance a public IP. | `string` | `private-subnet-az1` | no |
| `sgs` | Names of existing security groups in the VPC to attach | `list(string)` | `[]` | no |
| `ports_to_open` | Map of CIDR → rule name → `"proto/port"`, for example `"tcp/5432"` | `map(map(string))` | `null` | no |
| `user_data` | Extra user data, appended after the module's setup script | `string` | `null` | no |
| `ansible_password` | Password for the `ec2-user` login. Sensitive. | `string` | `null` | no |

## Outputs

| Name | Description |
|---|---|
| `ec2_details` | Object with `ec2_instance`, `vpc`, `subnet`, `sgs` (all security group IDs on the primary NIC), `primary_nic`, `private_ip`, `public_ip`, `root_block_device`, and `tags_all` |

## Behaviour to know about

- **AMI:** The setup script uses `dnf` and `useradd` and assumes Amazon Linux 2023. The `ami` variable's comment says "Amazon Linux 2 AMI", which conflicts with that. Confirm the AMI is AL2023 before you use it.
- **Instance replacement:** `user_data_replace_on_change = true`. Any change to `user_data` or `ansible_password` replaces the instance, and the IP changes.
- **Hard-coded sudo user:** The setup script writes a sudoers entry for the user `saanvi` to allow shutdown, poweroff, and reboot without a password. Change this in `main.tf` for any other user.
- **Root volume:** Fixed at 8 GiB gp3. It is not a variable.
- **Wait step:** The `local-exec` runs `aws ec2 wait instance-status-ok` with the shell's AWS CLI configuration. On Floci, set `AWS_ENDPOINT_URL` first, or the wait talks to real AWS.
- **Ports:** `ports_to_open` opens ports to the CIDRs you list. The example opens 5432 and 22 to `0.0.0.0/0`, so restrict the CIDR for anything beyond a lab.
