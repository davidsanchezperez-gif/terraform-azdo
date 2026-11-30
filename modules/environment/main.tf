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

# Libraries (custom wheels + environment.yml) come from the central OneLake
# store (GLB_PRD_LH_ManagementEnvironment/Files/To_install). The fabric
# provider cannot manage Environment libraries, so Terraform resolves the IDs
# and delegates to an idempotent Python script. It re-runs when the
# Environment, the `libraries` block (bump `revision` after the platform team
# drops new wheels) or the script itself change.
resource "terraform_data" "library_sync" {
  count = var.libraries != null && var.library_sync_enabled ? 1 : 0

  triggers_replace = {
    environment_id = fabric_environment.this.id
    libraries      = jsonencode(var.libraries)
    script_sha256  = filesha256(var.library_sync_script)
  }

  provisioner "local-exec" {
    command = join(" ", concat(
      [
        "python3", "\"${var.library_sync_script}\"",
        "--workspace-id", var.workspace_id,
        "--environment-id", fabric_environment.this.id,
        "--source-workspace-id", var.libraries.source_workspace_id,
        "--source-lakehouse-id", var.libraries.source_lakehouse_id,
        "--source-path", "\"${var.libraries.source_path}\"",
        "--public-libraries", "\"${var.libraries.public_libraries}\"",
      ],
      var.libraries.prune ? [] : ["--no-prune"],
    ))
  }

  # Runs after the settings publish to avoid EnvironmentAnotherOngoingPublishProcess.
  depends_on = [fabric_spark_environment_settings.this]
}
