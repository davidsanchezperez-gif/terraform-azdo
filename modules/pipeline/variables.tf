variable "azdo_project_id" {
  type = string
}

variable "repository_id" {
  type = string
}

variable "repository_name" {
  type = string
}

variable "default_branch" {
  type    = string
  default = "main"
}

variable "ci_yaml_path" {
  type = string
}

variable "cd_yaml_path" {
  type = string
}

variable "min_reviewers" {
  description = "Only used to size the plan-freshness window on the build-validation policy; the reviewer count itself lives in modules/repository."
  type        = number
  default     = 2
}
