# tf-cli-workspace-multi-env-dirs

A Terraform layout that keeps `dev` and `prod` in separate directories. Each environment has its own root configuration, its own state file, and its own provider settings. The application code is shared through a module.

This is the directory-per-environment alternative to [Terraform workspaces](../tf-cli-workspace). Use it when environments need different accounts, different credentials, or stricter isolation.

## Layout

```text
tf-cli-workspace-multi-env-dirs/
├── modules/
│   └── app/                      # shared code, used by every environment
│       ├── versions.tf
│       ├── variables.tf
│       ├── main.tf               # S3 bucket + public access block + versioning + encryption
│       └── outputs.tf
└── envs/
    ├── dev/                      # root configuration for dev
    │   ├── main.tf               # backend, provider, module call
    │   ├── outputs.tf
    │   └── backend.s3.tfbackend  # where dev's state lives
    └── prod/                     # root configuration for prod
        ├── main.tf
        ├── outputs.tf
        └── backend.s3.tfbackend  # where prod's state lives
```

## Concepts

| Piece | What it is | Has its own state? |
|---|---|---|
| `modules/app` | Reusable code: a module is called, not run directly | No |
| `envs/dev`, `envs/prod` | Root configurations: you run Terraform inside these | Yes, one each |

- **The module is shared.** Both environments call `../../modules/app`, so a change there applies to both the next time each environment is planned and applied.
- **Each environment is a root configuration.** Its `backend.s3.tfbackend` gives it a separate state key (`.../dev/terraform.tfstate` and `.../prod/terraform.tfstate`).
- **Each environment has its own provider.** `aws_profile` and `region` are variables in each `main.tf`, so `prod` can use a different account or role from `dev`.
- **Running Terraform in one directory never reads or changes the other.** That is the isolation this layout provides.

## Prerequisites

- Terraform `>= 1.5.0` (the S3 backend's `use_lockfile` needs Terraform `>= 1.10`)
- AWS credentials for the account you're targeting. Either use the default credential chain, or set `aws_profile` in the environment's `main.tf` to a profile from `~/.aws/config`.
- The state bucket `backups--ajaydwivedi` exists in `ap-south-1`, and your credentials can read and write objects in it.

## Using an environment

Each environment is used the same way. Replace `dev` with `prod` as needed.

Run commands from inside the environment directory, not from the repository root.

```bash
cd tf-aws/tf-cli-workspace-multi-env-dirs/envs/dev

# 1. Initialise: download providers and connect to this environment's state
terraform init -backend-config=backend.s3.tfbackend

# 2. Preview the changes
terraform plan

# 3. Apply them
terraform apply

# 4. Read outputs
terraform output bucket_name
```

Quick reference:

| Task | Command (run inside `envs/<env>/`) |
|---|---|
| Connect to the state | `terraform init -backend-config=backend.s3.tfbackend` |
| Preview | `terraform plan` |
| Apply | `terraform apply` |
| Show state | `terraform state list` |
| Show outputs | `terraform output` |
| Tear down | `terraform destroy` |

**Always check your directory before you apply.** `pwd` should end in `envs/dev` or `envs/prod`. Running `apply` from the wrong directory changes that environment's state, not the one you intended.

### Example: dev and prod side by side

```bash
# Dev
cd tf-aws/tf-cli-workspace-multi-env-dirs/envs/dev
terraform init -backend-config=backend.s3.tfbackend
terraform apply

# Prod, in its own directory with its own state
cd ../prod
terraform init -backend-config=backend.s3.tfbackend
terraform plan
```

Each environment creates a bucket named `tfdemo-app-<env>-<random hex>`, so the two never collide.

## Making a change to the shared code

Edit `modules/app/`, then plan each environment to see its effect:

```bash
cd envs/dev  && terraform plan
cd ../prod   && terraform plan
```

Apply to `dev` first, check it, then apply to `prod`.

## Adding a new environment

1. Copy an existing directory: `cp -r envs/dev envs/staging`
2. In `envs/staging/main.tf`, change the `env` value in the `module "app"` block to `"staging"` and the description text to match.
3. In `envs/staging/backend.s3.tfbackend`, change the `key` to `tf-cli-workspace-multi-env-dirs/staging/terraform.tfstate`.
4. Set `aws_profile` and `region` in `main.tf` to the target account.
5. Run `terraform init -backend-config=backend.s3.tfbackend`, then `terraform plan`.

## Workspaces inside an environment (optional)

Each environment directory can also use Terraform workspaces, but that defeats the point of this layout. Keep to one state per directory: a second workspace in `envs/dev` would hold state in the same bucket with a different key, and a `workspace select` mistake would put you in the wrong environment without any change to the directory. Use [tf-cli-workspace](../tf-cli-workspace) if you want workspaces.

## Isolation: what this does and does not give you

- **State is separated by key, not by bucket.** Both environments write to the same `backups--ajaydwivedi` bucket, under different keys. For stronger separation, give each environment its own bucket in its own account, and change the `bucket` in its `backend.s3.tfbackend`.
- **Provider credentials are separated.** Set a different `aws_profile` (or an `assume_role` block) per environment to keep dev code from reaching prod resources.
- **The shared module is not versioned.** Both environments read the same files on disk. To let `prod` lag behind `dev`, publish the module to a Git tag or registry and point each environment at a different version.

## Cleaning up

```bash
cd envs/dev  && terraform destroy
cd ../prod   && terraform destroy
```

Destroying one environment doesn't touch the other.

## Verification status

- `terraform validate` passes for both `envs/dev` and `envs/prod`.
- `terraform plan` in `envs/dev` succeeded against the S3 backend: 5 to add, 0 to change, 0 to destroy.
- Nothing has been applied, so no resources exist yet.
