variable "group" {
  description = "User group to be created"
  type = string

  validation {
    condition     = length(var.group) >= 3
    error_message = "Group name should be mor than 5 characters long."
  }
}

variable "group_owner_email" {
  description = "Email of team that owns the group"
  type = string

  validation {
    condition = can(regex("^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\\.[a-zA-Z]{2,}$", var.group_owner_email))
    error_message = "Group owner_email must have a valid email address."
  }
}

variable "users" {
  description = "Users to add to the group"
  type = map(object({
    full_name = string
    owner_email = string
  }))

  validation {
    condition = length(var.users) > 0
    error_message = "The group_users list must contain at least one user."
  }

  validation {
    condition     = alltrue([for username, user_details in var.users : can(regex("^[a-z0-9]+$", username))])
    error_message = "Every username key in var.users must contain only lowercase letters and numbers."
  }

  validation {
    condition = alltrue([for username, user_details in var.users: can(regex("^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\\.[a-zA-Z]{2,}$", user_details.owner_email))])
    error_message = "Every user in var.users must have a valid owner_email address."
  }
}

variable "group_permissions" {
  description = "Permissions for the group"
  type = list(string)

  validation {
    condition = length(var.group_permissions) > 0
    error_message = "The group_permissions list must contain at least one permission."
  }
}

variable "group_bucket_prefix" {
  description = "s3 bucket + prefix assigned for the group"
  type = string
  default = null

  validation {
    condition = var.group_bucket_prefix == null ? true : can(regex(
      "^[a-z0-9][a-z0-9.-]{1,61}[a-z0-9](?:/[a-zA-Z0-9!_.*'()-]+(?:/[a-zA-Z0-9!_.*'()-]+)*/?)?$",
      var.group_bucket_prefix
    ))
    error_message = "Must be null, a valid S3 bucket name ('my-bucket'), or '<bucket-name>/<prefix>' ('my-bucket/team-a/')."
  }
}

