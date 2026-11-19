variable "name" {
  type        = string
  description = "Deployment pipeline display name."
}

variable "description" {
  type        = string
  description = "Deployment pipeline description."
  default     = ""
}

variable "stages" {
  type = list(object({
    display_name = string
    description  = string
    is_public    = bool
    workspace_id = optional(string)
  }))
  description = "Two to ten deployment pipeline stages; workspace assignment is optional."

  validation {
    condition     = length(var.stages) >= 2 && length(var.stages) <= 10
    error_message = "A Fabric deployment pipeline must have between 2 and 10 stages."
  }
}

variable "principal" {
  type = object({
    id   = string
    type = string
  })
  description = "Legacy single Admin principal. Use admins for new pipelines; adopting an existing grant into admins requires a reviewed state migration."
  default     = null

  validation {
    condition     = var.principal == null ? true : contains(["User", "Group", "ServicePrincipal", "ServicePrincipalProfile"], var.principal.type)
    error_message = "principal.type must be User, Group, ServicePrincipal, or ServicePrincipalProfile."
  }
}

variable "admins" {
  type = list(object({
    id   = string
    type = string
  }))
  description = "Pipeline Admin principals, keyed by type and case-normalized Object ID. Use either admins or the legacy principal input."
  default     = []

  validation {
    condition     = var.principal != null ? length(var.admins) == 0 : length(var.admins) > 0
    error_message = "Supply either a non-empty admins list or the legacy principal, not both."
  }
  validation {
    condition     = alltrue([for admin in var.admins : contains(["User", "Group", "ServicePrincipal", "ServicePrincipalProfile"], admin.type)])
    error_message = "Each admin.type must be User, Group, ServicePrincipal, or ServicePrincipalProfile."
  }
  validation {
    condition     = length(distinct([for admin in var.admins : "${admin.type}:${lower(admin.id)}"])) == length(var.admins)
    error_message = "admins must not contain duplicate principal types and Object IDs, ignoring ID casing."
  }
}