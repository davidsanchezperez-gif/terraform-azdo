variable "layer" {
  description = "Logical layer/program code, e.g. \"dda\"."
  type        = string
}

variable "project_key" {
  description = "Logical project code as declared in config.yaml, e.g. \"enr_refdata\"."
  type        = string
}

variable "environment" {
  description = "Environment code (FET/INT/LAB/DEV/QUA/PRD) or \"\" for environment-agnostic artifacts."
  type        = string
  default     = ""
}

variable "common_tags" {
  description = "Tags/metadata to merge into this project's computed tag set."
  type        = map(string)
  default     = {}
}
