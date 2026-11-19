# fabric_data_pipeline.

resource "fabric_data_pipeline" "this" {
  display_name = var.name
  workspace_id = var.workspace_id

  # [TO CONFIRM] Same as the notebook module: verify the actual
  # definition/content attribute against the pinned provider version.
}
