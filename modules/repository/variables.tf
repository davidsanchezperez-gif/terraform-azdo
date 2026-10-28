variable "azdo_project_id" {
  type = string
}

variable "repository_name" {
  type = string
}

variable "default_branch" {
  type    = string
  default = "main"
}

variable "initial_folders" {
  description = "Placeholder folders scaffolded into the repo on first commit (e.g. [\"src\", \"pipelines\", \"tests\"])."
  type        = list(string)
  default     = ["src", "pipelines", "tests"]
}

variable "technical_owner" {
  type = string
}

variable "business_owner" {
  type = string
}

variable "itsm_ticket" {
  type    = string
  default = null
}

variable "display_name" {
  type = string
}

# ---- Branch policy configuration (SDG_Fabric_Automation.pdf §6C.5) ----

variable "min_reviewers" {
  description = "Minimum number of PR reviewers other than the author. Bank-wide minimum for production-impacting code is 2."
  type        = number
  default     = 2
}

variable "require_codeowners" {
  type    = bool
  default = true
}

variable "block_direct_push_to_main" {
  type    = bool
  default = true
}

variable "squash_merge_only" {
  type    = bool
  default = true
}

variable "require_comment_resolution" {
  type    = bool
  default = true
}

variable "contributors_group_descriptor" {
  description = "Descriptor of the AZDO group whose direct-push rights on the protected branch are restricted (identity/group management is DSI-owned; this repo only references the descriptor DSI provisions, per §I.3 'DSI owns the how and the where')."
  type        = string
  default     = null
}

variable "ci_yaml_path" {
  description = "Path, relative to repo root, where the starter CI pipeline YAML is committed."
  type        = string
  default     = "pipelines/azure-pipelines-ci.yml"
}

variable "cd_yaml_path" {
  description = "Path, relative to repo root, where the starter CD/promotion pipeline YAML is committed."
  type        = string
  default     = "pipelines/azure-pipelines-cd.yml"
}

# variable "sonarqube_service_connection" {
#   type = string
# }

variable "agent_pool_name" {
  type = string
}

variable "target_environments" {
  type = list(string)
}

variable "environment_names" {
  description = "Map of environment code (DEV/QUA/PRD/...) to the fully-qualified AZDO Environment name that module.environment will create for it (computed once in the root module via modules/naming, so both sides always agree)."
  type        = map(string)
}

variable "codeowners_emails" {
  description = "Reviewers required by CODEOWNERS (must be a subset of, or overlap with, PR-approver lists in GitHub-style CODEOWNERS enforcement — mirrors §6C.5)."
  type        = list(string)
  default     = []
}

variable "tags" {
  description = "Standard tag/metadata map from modules/naming. Azure Repos has no native resource-tagging API today, so this is not attached to any resource yet; kept as an explicit input (rather than omitted) so the wiring is a one-line change if/when the provider adds support, and so every module in this repo has a consistent, discoverable interface."
  type        = map(string)
  default     = {}
}
