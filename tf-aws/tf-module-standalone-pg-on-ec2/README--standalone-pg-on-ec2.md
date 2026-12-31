# Standalone PostgreSQL on EC2

Terraform creates one EC2 instance in an existing VPC and subnet, with ports 22 and 5432 open. Ansible then configures PostgreSQL on that instance.

## What Terraform creates

Values come from `envs/root-main.tf` and `modules/ec2`.

- EC2 instance `my-postgres` in subnet `public-subnet-az1` of the VPC tagged `Name = my-vpc`
- Security group `my-postgres-sg` with ingress tcp/22 and tcp/5432 from `0.0.0.0/0`, and allow-all egress
- Root volume: 8 GiB gp3 (fixed in the module)
- Public IP, because the subnet name contains "public"
- First-boot setup through cloud-init: the `ec2-user` login (created on floci), a `sudo-nopw` group, and SSH keys seeded from `root` when `ec2-user` has none
- `hosts.yaml` in the env directory updated with the instance IP and `floci_active`, by a `local-exec` step

## Prerequisites

These must exist before `terraform apply`. Terraform does not create them.

- A VPC tagged `Name = my-vpc`
- A subnet tagged `Name = public-subnet-az1` in that VPC
- An EC2 key pair named `ssh-key` (`var.ssh_key_name`). The local `.pem` file is `~/.ssh/<aws|floci>-ssh-key.pem`.
- Optional: an `ec2-user` password, set with `export TF_VAR_ansible_password='...'`

## Environments

`envs/aws` and `envs/floci` both link to the shared root files in `envs/`. The environment is picked from the account ID: `000000000000` means Floci, anything else means AWS.

| | AWS | Floci |
|---|---|---|
| Directory | `envs/aws` | `envs/floci` |
| SSH user | `ec2-user` | `ec2-user` |
| Key file | `~/.ssh/aws-ssh-key.pem` | `~/.ssh/floci-ssh-key.pem` |

## Deploy

```bash
cd envs/aws      # or: cd envs/floci

terraform init
terraform plan
terraform apply
```

After apply, `hosts.yaml` in the env directory holds the instance IP. Run the Ansible playbook `playbook-install-pg-on-ec2.yml` against it with the matching `ansible.cfg` (`ansible.cfg.aws` or `ansible.cfg.floci`).

## Outputs

- `caller_identity`: account ID, ARN, and user ID of the caller
- `ec2_details`: instance ID, VPC, subnet, security groups, private and public IP, and root volume details
- `ssh_connection`: SSH command for the instance
- `postgres_connection`: `psql` command. It reads the password from `$TF_VAR_my_password`, which no file defines. Set that variable yourself, or remove the password part.

## Known limitations

- Changing `ansible_password` or `user_data` replaces the instance, because `user_data_replace_on_change` is set. The IP changes too.
- `terraform destroy` leaves `hosts.yaml` unchanged.
- The `wait` step uses the AWS CLI from your shell, not the Terraform provider endpoint. On Floci, that step only works if `AWS_ENDPOINT_URL` points at the emulator.
