variable "name" {
  type        = string
  description = <<-EOT
    Display name of the already-existing Fabric workspace to look up
    (selected configuration -> artifacts[].name). Must exactly match a workspace
    already provisioned by DSI (proposal section I.2) — this module does
    not create workspaces.
  EOT
}

variable "skip_capacity_state_validation" {
  type        = bool
  description = "Skip capacity state lookup when the caller cannot list capacities. Independently confirm the capacity is active before every plan/apply; inactive capacities can cause item read failures and state drift."
  default     = false
  nullable    = false
}

variable "role_assignments" {
  type = list(object({
    principal = object({
      id   = string
      type = string
    })
    role = string
  }))
  description = "Optional workspace roles for users, groups, or service principals."
  default     = []

  validation {
    condition = alltrue([
      for assignment in var.role_assignments : contains(
        ["Admin", "Member", "Contributor", "Viewer"],
        assignment.role
      )
    ])
    error_message = "Workspace role must be Admin, Member, Contributor, or Viewer."
  }

  validation {
    condition = alltrue([
      for assignment in var.role_assignments : contains(
        ["User", "Group", "ServicePrincipal", "ServicePrincipalProfile"],
        assignment.principal.type
      )
    ])
    error_message = "Principal type must be User, Group, ServicePrincipal, or ServicePrincipalProfile."
  }
}
