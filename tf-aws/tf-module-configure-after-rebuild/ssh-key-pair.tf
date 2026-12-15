resource "terraform_data" "ssh_key_pair" {
  # Store all values needed at destroy-time inside 'input'
  input = {
    key_name     = var.ssh_key_name
    key_filename = "${local.is_emulator_active ? "floci" : "aws"}-${var.ssh_key_name}.pem"
  }

  provisioner "local-exec" {
    command = <<-EOT
      aws ec2 create-key-pair \
        --key-name ${self.input.key_name} \
        --query 'KeyMaterial' \
        --output text > ~/.ssh/${self.input.key_filename} && chmod 600 ~/.ssh/${self.input.key_filename}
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


