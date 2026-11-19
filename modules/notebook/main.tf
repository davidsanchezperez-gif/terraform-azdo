# fabric_notebook. Content is version-controlled in the repository (section
# 1, artifact-type matrix: "Notebooks" -> Notes: "Content version-controlled
# in the repository"). The source .ipynb/.py path is passed via
# var.definition_path.

resource "fabric_notebook" "this" {
  display_name = var.name
  workspace_id = var.workspace_id
  format       = "py"

  definition = {
    "notebook-content.py" = {
      source = var.source_path
      tokens = {
        EnvironmentID = var.environment_id
        WorkspaceID   = var.workspace_id
      }
    }
  }
}
