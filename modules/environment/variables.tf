variable "azdo_project_id" {
  type = string
}

variable "name" {
  description = "AZDO Environment name, referenced by the `environment:` key in the CD YAML pipeline."
  type        = string
}

variable "environment_code" {
  description = "FET/INT/LAB/DEV/QUA/PRD."
  type        = string
}

variable "description" {
  type    = string
  default = "Managed by dda-iac-terraform-azdo. Do not edit manually."
}

variable "approvers" {
  description = "Descriptors (unique identifiers) of the named approvers required before a deployment to this environment proceeds. Only populated for gated environments (PRD)."
  type        = list(string)
  default     = []
}

variable "min_approvers" {
  type    = number
  default = 1
}

variable "instructions" {
  type    = string
  default = "Review the attached Terraform plan / deployment plan before approving."
}
