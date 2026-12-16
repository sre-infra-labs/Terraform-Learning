resource "terraform_data" "ssh_key_aws" {
  count = !local.is_emulator_active ? 1 : 0

  # Store all values needed at destroy-time inside 'input'
  input = {
    key_name     = var.ssh_key_name
    key_filename = "aws-${var.ssh_key_name}.pem"
  }

  provisioner "local-exec" {
    command = <<-EOT
      set -e
      KEY_FILE=~/.ssh/${self.input.key_filename}
      if [ -s "$KEY_FILE" ]; then
        echo "Key file $KEY_FILE already present, skipping key creation"
        exit 0
      fi
      # File exists but is empty (left by a failed run): remove it
      if [ -e "$KEY_FILE" ]; then
        echo "Removing empty key file $KEY_FILE"
        rm -f "$KEY_FILE"
      fi

      aws ec2 create-key-pair \
        --key-name ${self.input.key_name} \
        --query 'KeyMaterial' \
        --output text > "$KEY_FILE.tmp"
      mv "$KEY_FILE.tmp" "$KEY_FILE"
      chmod 600 "$KEY_FILE"
    EOT
  }

  provisioner "local-exec" {
    when    = destroy
    command = <<-EOT
      aws ec2 delete-key-pair --key-name ${self.input.key_name}
      rm -f ~/.ssh/${self.input.key_filename}
    EOT
  }
}

resource "terraform_data" "ssh_key_floci" {
  count = local.is_emulator_active ? 1 : 0

  # Store all values needed at destroy-time inside 'input'
  input = {
    key_name     = var.ssh_key_name
    key_filename = "floci-${var.ssh_key_name}.pem"
  }

  # Floci may already hold a key pair with this name (e.g. from an earlier run
  # whose state was lost). AWS only returns KeyMaterial at creation, so a
  # duplicate can't be recovered: delete it and recreate. The PEM is written to
  # a temp file and moved into place only on success, so a failure never leaves
  # an empty key file behind.
  # Force the AWS CLI to the emulator. Without this, the CLI uses the shell's
  # real AWS credentials and acts on the real account instead of floci.
  provisioner "local-exec" {
    environment = {
      AWS_ENDPOINT_URL      = var.endpoint
      AWS_ACCESS_KEY_ID     = "test"
      AWS_SECRET_ACCESS_KEY = "test"
      AWS_REGION            = "ap-south-1"
    }
    command = <<-EOT
      set -e
      KEY_FILE=~/.ssh/${self.input.key_filename}
      if [ -s "$KEY_FILE" ]; then
        echo "Key file $KEY_FILE already present, skipping key creation"
        exit 0
      fi
      # File exists but is empty (left by a failed run): remove it
      if [ -e "$KEY_FILE" ]; then
        echo "Removing empty key file $KEY_FILE"
        rm -f "$KEY_FILE"
      fi

      aws ec2 create-key-pair \
        --key-name ${self.input.key_name} \
        --query 'KeyMaterial' \
        --output text > "$KEY_FILE.tmp"
      mv "$KEY_FILE.tmp" "$KEY_FILE"
      chmod 600 "$KEY_FILE"
    EOT
  }

  provisioner "local-exec" {
    when    = destroy
    command = <<-EOT
      aws ec2 delete-key-pair --key-name ${self.input.key_name}
      rm -f ~/.ssh/${self.input.key_filename}
    EOT
  }
}

locals {
  ssh_key_name = local.is_emulator_active ? terraform_data.ssh_key_floci[0].input.key_name : terraform_data.ssh_key_aws[0].input.key_name
  ssh_key_filename = local.is_emulator_active ? terraform_data.ssh_key_floci[0].input.key_filename : terraform_data.ssh_key_aws[0].input.key_filename
  ssh_key_file_path = "~/.ssh/${local.ssh_key_filename}"
}

