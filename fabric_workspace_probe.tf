variable "fabric_dev_workspace_probe" {
  type        = bool
  description = "Run the one-off Fabric API assignment probe for the Platform Processing DEV stage during apply."
  default     = false

  validation {
    condition = !var.fabric_dev_workspace_probe || (
      var.environment == "DEV" &&
      local.project_name == "platform-automation-processing" &&
      try(local.config.deployment_pipeline_creation_test.name, "") == "pl_platform_processing_empty_test" &&
      contains(keys(local.workspaces_by_name), "GLB DEV PLATFORM AUTOMATION PROCESSING")
    )
    error_message = "The Fabric workspace probe requires environment=DEV and the Platform Processing diagnostic pipeline and workspace."
  }
}

resource "terraform_data" "fabric_dev_workspace_probe" {
  count = var.fabric_dev_workspace_probe ? 1 : 0

  input = {
    pipeline_id  = fabric_deployment_pipeline.creation_test["processing"].id
    workspace_id = module.workspace["GLB DEV PLATFORM AUTOMATION PROCESSING"].id
  }

  provisioner "local-exec" {
    interpreter = ["bash", "-c"]
    command     = "bash \"${path.module}/scripts/probe-fabric-dev-workspace.sh\""
    environment = {
      PROBE_PIPELINE_ID  = self.input.pipeline_id
      PROBE_WORKSPACE_ID = self.input.workspace_id
    }
  }
}
