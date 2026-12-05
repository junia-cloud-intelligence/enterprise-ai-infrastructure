variable "location" {
  description = "Azure deployment region."
  type        = string
}

variable "tags" {
  description = "Mandatory governance tags."
  type        = map(string)
}

variable "vnet_cidr" {
  type = string
}

variable "app_subnet_cidr" {
  type = string
}

variable "data_subnet_cidr" {
  type = string
}
