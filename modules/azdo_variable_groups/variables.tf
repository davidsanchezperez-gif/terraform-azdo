variable "project_id" {
  type = string
}

variable "manage_groups" {
  description = "Create/manage declared groups; false looks them up by name. Detach existing managed state before disabling."
  type        = bool
  default     = true
}

variable "authorize_managed_groups" {
  description = "Manage pipeline access for declared groups, including when those groups are looked up."
  type        = bool
  default     = true
}

variable "authorize_shared_groups" {
  description = "Explicit opt-in to manage pipeline access for referenced shared groups. Requires administration rights."
  type        = bool
  default     = false
}

variable "groups" {
  description = "Managed non-secret variables or Key Vault secret names. Never put secret values in this map."
  type = map(object({
    variables = optional(map(string), {})
    key_vault = optional(object({
      name                = string
      service_endpoint_id = string
      secret_names        = set(string)
    }))
  }))

  validation {
    condition     = alltrue([for group in values(var.groups) : group.key_vault == null ? length(group.variables) > 0 : length(group.variables) == 0 && length(group.key_vault.secret_names) > 0])
    error_message = "A group must contain either non-empty plain variables OR Key Vault secret names. The provider does not allow mixing these modes in one group."
  }
  validation {
    condition = alltrue([
      for group in values(var.groups) :
      length(distinct([for name in keys(group.variables) : lower(name)])) == length(group.variables)
    ])
    error_message = "Variable names within a group must be unique ignoring case, as Azure DevOps treats names case-insensitively."
  }
}

variable "referenced_groups" {
  description = "All variable group names referenced by the pipeline templates; unmanaged groups are looked up, never recreated."
  type        = set(string)
}

variable "pipeline_ids" {
  type = map(number)
}
