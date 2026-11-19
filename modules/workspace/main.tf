# Workspaces are provisioned by DSI's automation (ITSM request -> DSI
# Automatic Process, proposal section I.2), not by this repository. SDG's
# Terraform NEVER creates a fabric_workspace resource — it only looks up an
# already-existing workspace by display name so other modules (lakehouse,
# notebook, data_pipeline, environment...) can reference its ID.
#
# Explicit workspace role assignments declared in the selected YAML are managed
# here; all other workspace access remains externally managed.

data "fabric_workspace" "this" {
  display_name                   = var.name
  skip_capacity_state_validation = var.skip_capacity_state_validation
}

resource "fabric_workspace_role_assignment" "this" {
  for_each = {
    for assignment in var.role_assignments :
    "${assignment.principal.type}:${assignment.principal.id}" => assignment
  }

  workspace_id = data.fabric_workspace.this.id
  principal    = each.value.principal
  role         = each.value.role
}
