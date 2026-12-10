locals {
  ssh_key_name = "ssh-key"
  ssh_key_filename = "floci-ssh-key.pem"
}

resource "terraform_data" "floci_key_pair" {
  provisioner "local-exec" {
    command = <<-EOT
      aws ec2 create-key-pair \
        --key-name ${local.ssh_key_name} \
        --query 'KeyMaterial' \
        --output text > ~/.ssh/${local.ssh_key_filename} && chmod 400 ~/.ssh/${local.ssh_key_filename}
    EOT
  }

  # Optional: Clean up the key pair in AWS and locally on 'terraform destroy'
  provisioner "local-exec" {
    when    = destroy
    command = <<-EOT
      aws ec2 delete-key-pair --key-name ${local.ssh_key_name}
      rm -f ~/.ssh/${local.ssh_key_filename}
    EOT
  }
}

