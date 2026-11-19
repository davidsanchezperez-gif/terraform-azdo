# fabric_warehouse. Same protection as lakehouse: prevent_destroy (section 2:
# "Protection against accidental deletion").

resource "fabric_warehouse" "this" {
  display_name = var.name
  workspace_id = var.workspace_id

  lifecycle {
    prevent_destroy = true
  }
}
