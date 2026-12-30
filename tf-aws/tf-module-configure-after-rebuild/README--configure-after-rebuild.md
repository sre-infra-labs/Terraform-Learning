# Configre AWS/Floci for Usage

Create required objects like -

- vpc
- subnets (public + private)
- security groups in vpc
- s3 bucket & prefixes
- db subnet groups
- iam roles anywhere trust anchor
- iam roles anywhere roles/profiles (pgbackrest, admin, rds)

## To deploy terraform IAC

```bash
cd /stale-storage/GitHub/Terraform-Learning/tf-aws/tf-module-configure-after-rebuild/

# go to specific directory
cd ./envs/floci/ # for floci
# or
cd ./envs/aws/ # for aws

terraform plan
terraform apply

# to replace only a particular state
cd ./envs/floci/ # for floci
terraform state list
terraform apply -replace='terraform_data.ssh_key_floci[0]'
```

## Sample INPUT

```terraform
data "aws_caller_identity" "current" {}

module "vpc" {
  source = "./modules/vpc"

  vpc_config = {
    cidr_block = "10.0.0.0/16"
    name = "my-vpc"
  }

  subnet_config = {
    private-subnet-az1 = {
      cidr_block = "10.0.1.0/24"
      az = "ap-south-1a"
    }
    private-subnet-az2 = {
      cidr_block = "10.0.2.0/24"
      az = "ap-south-1b"
    }
    private-subnet-az3 = {
      cidr_block = "10.0.3.0/24"
      az = "ap-south-1c"
    }

    public-subnet-az1 = {
      cidr_block = "10.0.101.0/24"
      az = "ap-south-1a"
      public = true
    }
    public-subnet-az2 = {
      cidr_block = "10.0.102.0/24"
      az = "ap-south-1b"
      public = true
    }
    public-subnet-az3 = {
      cidr_block = "10.0.103.0/24"
      az = "ap-south-1c"
      public = true
    }
  }
}

```

## Generate a client certificate for an on-prem host (IAM Roles Anywhere)

The host authenticates to AWS with a certificate signed by the on-prem CA (`ca.crt` / `ca.key` in `~/.ssh/ca-certificates/`). The certificate's **subject CN** must be listed in the `cn_*` variable of the role the host should assume (`cn_pgbackrest`, `cn_admin` or `cn_rds`).

Set these once. Replace the values for each host:

```bash
export CA_DIR=~/.ssh/ca-certificates      # machine holding ca.key
export HOST_CN=onprem-host01              # CN for this host, must match Terraform exactly
export CERT_DAYS=365                      # validity of the device certificate
export ROLE_KEY=pgbackrest                # pgbackrest | admin | rds
```

### 1. On the on-prem host: create the private key and CSR

The private key never leaves the host.

```bash
mkdir -p ~/.aws-ra && cd ~/.aws-ra
openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:2048 -out "${HOST_CN}.key"
chmod 600 "${HOST_CN}.key"
openssl req -new -key "${HOST_CN}.key" -subj "/CN=${HOST_CN}" -out "${HOST_CN}.csr"
openssl req -in "${HOST_CN}.csr" -noout -subject   # should print: subject=CN = onprem-host01
```

Copy only the CSR to the CA machine:

```bash
scp ~/.aws-ra/${HOST_CN}.csr <ca-user>@<ca-machine>:${CA_DIR}/
```

### 2. On the CA machine: sign the CSR

`client-ext.cnf` (already in `${CA_DIR}`) sets `extendedKeyUsage=clientAuth`, which Roles Anywhere requires.

```bash
cd "${CA_DIR}"
openssl x509 -req -in "${HOST_CN}.csr" \
  -CA ca.crt -CAkey ca.key -CAcreateserial \
  -out "${HOST_CN}.crt" -days "${CERT_DAYS}" -sha256 \
  -extfile client-ext.cnf

openssl verify -CAfile ca.crt "${HOST_CN}.crt"           # must print: OK
openssl x509 -in "${HOST_CN}.crt" -noout -subject -issuer -dates -ext extendedKeyUsage
```

Copy the signed certificate back to the host (the CA `ca.crt` is also needed there for reference):

```bash
scp "${CA_DIR}/${HOST_CN}.crt" <host-user>@<on-prem-host>:~/.aws-ra/
```

### 3. Add the CN to the role in Terraform

Edit `envs/roles-anywhere.tf` and add `HOST_CN` to the list for the role. Example for pgbackrest and admin:

```terraform
module "roles_anywhere" {
  source = "../../modules/roles-anywhere"

  ca_certificate         = var.ca_certificate
  pgbackrest_bucket_name = aws_s3_bucket.main.bucket

  cn_pgbackrest = ["sqlbuntu", "sqlred", "onprem-host01"]
  cn_admin      = ["onprem-host01"]
}
```

Apply it (`TF_VAR_ca_certificate` must be set, see above):

```bash
cd /stale-storage/GitHub/Terraform-Learning/tf-aws/tf-module-configure-after-rebuild/envs/aws/
export TF_VAR_ca_certificate="$(cat ~/.ssh/ca-certificates/ca.crt)"
terraform plan
terraform apply
```

### 4. Verify with the AWS CLI

Look up the ARNs (names follow the module's `name_prefix`, default `onprem`):

```bash
TRUST_ANCHOR_ARN=$(aws rolesanywhere list-trust-anchors \
  --query "trustAnchors[?name=='onprem-labnetwork-ca'].trustAnchorArn" --output text)

PROFILE_ARN=$(aws rolesanywhere list-profiles \
  --query "profiles[?name=='onprem-${ROLE_KEY}'].profileArn" --output text)

ROLE_ARN=$(aws iam get-role --role-name "onprem-ra-${ROLE_KEY}" \
  --query 'Role.Arn' --output text)

echo "$TRUST_ANCHOR_ARN"; echo "$PROFILE_ARN"; echo "$ROLE_ARN"
```

Confirm the CN is in the role's trust policy:

```bash
aws iam get-role --role-name "onprem-ra-${ROLE_KEY}" \
  --query 'Role.AssumeRolePolicyDocument' --output json | grep -n "x509Subject/CN" -A3
```

Test the certificate on the host (needs `aws_signing_helper` installed; it is the AWS IAM Roles Anywhere credential helper):

```bash
aws_signing_helper credential-process \
  --certificate ~/.aws-ra/${HOST_CN}.crt \
  --private-key ~/.aws-ra/${HOST_CN}.key \
  --trust-anchor-arn "$TRUST_ANCHOR_ARN" \
  --profile-arn "$PROFILE_ARN" \
  --role-arn "$ROLE_ARN"
```

A successful run prints JSON with `AccessKeyId`, `SecretAccessKey` and `SessionToken`. Then add the profile to `~/.aws/config` (the snippet from `terraform output -raw aws_config_snippet`, with the cert and key paths replaced) and check:

```bash
cat >> ~/.aws/config <<EOF
[profile onprem-${ROLE_KEY}]
credential_process = aws_signing_helper credential-process --certificate $HOME/.aws-ra/${HOST_CN}.crt --private-key $HOME/.aws-ra/${HOST_CN}.key --trust-anchor-arn ${TRUST_ANCHOR_ARN} --profile-arn ${PROFILE_ARN} --role-arn ${ROLE_ARN}
region = ap-south-1
EOF

aws sts get-caller-identity --profile "onprem-${ROLE_KEY}"
```

The `get-caller-identity` output should show `assumed-role/onprem-ra-<role>/...`. If it fails with `AccessDenied`, check that `HOST_CN` matches the certificate subject exactly (`openssl x509 -in ~/.aws-ra/${HOST_CN}.crt -noout -subject`) and that it is in the role's `cn_*` list. Then run `terraform apply` again.





