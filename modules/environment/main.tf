# fabric_environment (Spark configuration, libraries, etc. attached to the
# workspace).

resource "fabric_environment" "this" {
  display_name = var.name
  workspace_id = var.workspace_id
}

resource "fabric_spark_environment_settings" "this" {
  environment_id     = fabric_environment.this.id
  workspace_id       = var.workspace_id
  publication_status = "Published"
  runtime_version    = "2.0"
}
