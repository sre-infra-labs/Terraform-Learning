# STEP 5 - inputs of pgbackrest-s3

variable "bucket_name" {
  type = string
}

variable "tags" {
  type    = map(string)
  default = {}
}
