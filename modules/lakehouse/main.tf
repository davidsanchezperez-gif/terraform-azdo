# fabric_lakehouse. Mandatory protection: prevent_destroy (proposal sections
# 1, 2 and 6C.2) — any plan that destroys this resource must go through
# env0's reinforced approval gate plus the associated ITSM Change.

resource "fabric_lakehouse" "this" {
  display_name = var.name
  workspace_id = var.workspace_id

  configuration = {
    enable_schemas = true
  }
}
