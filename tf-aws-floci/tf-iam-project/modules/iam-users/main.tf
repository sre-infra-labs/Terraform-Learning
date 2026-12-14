# create iam group
resource "aws_iam_group" "group" {
  name = var.group
  # path = "/users/"
}

# assign group permissions
resource "aws_iam_group_policy_attachment" "permissions" {
  count = length(var.group_permissions)

  group = aws_iam_group.group.id
  policy_arn = "arn:aws:iam::aws:policy/${var.group_permissions[count.index]}"
}

# create iam users
resource "aws_iam_user" "users" {
  for_each = var.users
  name = each.key

  tags = {
    FullName = each.value.full_name
    Owner = each.value.owner_email
  }
}

# add iam users to iam group
resource "aws_iam_user_group_membership" "membership" {
  for_each = var.users
  user = aws_iam_user.users[each.key].id

  groups = [aws_iam_group.group.id]
}

