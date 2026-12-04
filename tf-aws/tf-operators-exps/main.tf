terraform {}

# number list
variable "num_list" {
  type = list(number)
  default = [ 1,2,3,4,5 ]
}

# Object list of person
variable "person_list" {
  type = list(object({
    fname = string
    lname = string
  }))

  default = [ {
      fname = "Ajay"
      lname = "Dwivedi"
    }, {
      fname = "Priti"
      lname = "Sharma"
    }
  ]
}

# Dict
variable "map_list" {
  type = map(number)
  default = {
    "one" = 1
    "two" = 2
    "three" = 3
  }
}

# Calculations
locals {
  mul = 2 * 8
  add = 2 + 2
  eq = 2 != 3

  # square the list
  square = [for num in var.num_list: num*num]
  even_square = [for num in var.num_list: num*num if num%2==0]
  odd_square = [for num in var.num_list: num*num if num%2!=0]

  # To get only fname from person list
  fname_list = [for person in var.person_list: person.fname]

  # Work with map
  map_info = [for k,v in var.map_list: k]

  double_map = {for k,v in var.map_list: k=>v*2 }
}

output "result" {
  value = local.double_map
  # value = var.num_list
}



