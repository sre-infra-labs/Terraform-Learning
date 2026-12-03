
resource "random_id" "rand_id" {
  byte_length = 8
}

# Configure the AWS Provider
provider "aws" {
  region = var.region
}

