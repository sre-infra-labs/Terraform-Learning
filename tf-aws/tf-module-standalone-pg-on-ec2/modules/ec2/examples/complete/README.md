# Complete example: ec2 module

Creates one PostgreSQL host with the `ec2` module, with SSH and PostgreSQL ports open.

## Before you run it

- A VPC tagged `Name = my-vpc` exists in `ap-south-1`
- A subnet tagged `Name = public-subnet-az1` exists in that VPC
- An EC2 key pair named `ssh-key` exists
- The AMI in `main.tf` is an Amazon Linux 2023 image for `ap-south-1`

## Run

```bash
cd modules/ec2/examples/complete
terraform init
terraform plan
terraform apply
```

## Outputs

- `ec2_details`: instance ID, VPC, subnet, security group IDs, private and public IP, root volume details, and tags

## Clean up

```bash
terraform destroy
```

Without a backend, Terraform writes local state (`terraform.tfstate`) in this directory. Keep it out of version control.
