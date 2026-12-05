variable "name_suffix" {
  description = "Stable, globally unique suffix shared by project resources."
  type        = string
  default     = "299637307"
  validation {
    condition     = can(regex("^[0-9]{6,12}$", var.name_suffix))
    error_message = "Use a stable numeric suffix containing 6 to 12 digits."
  }
}

variable "operator_object_id" {
  description = "Entra object ID of the operator who initializes SQL and uploads data/images. Set through TF_VAR_operator_object_id."
  type        = string
}

variable "operator_login" {
  description = "Entra user principal name of the SQL administrator. Set through TF_VAR_operator_login."
  type        = string
}

variable "operator_public_ip" {
  description = "Temporary approved public IPv4 address for initial SQL and Blob access. Set through TF_VAR_operator_public_ip; set empty after bootstrapping from an authorized network."
  type        = string
  validation {
    condition     = var.operator_public_ip == "" || can(cidrnetmask("${var.operator_public_ip}/32"))
    error_message = "Enter a public IPv4 address without a CIDR suffix, or an empty string."
  }
}
