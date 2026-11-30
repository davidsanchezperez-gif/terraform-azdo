variable "config_path" {
  type        = string
  description = "Project/environment YAML under configs/, relative to the Terraform root (contract, section 8)."
  default     = "./configs/platform-automation-processing/fet.yaml"
}

variable "environment" {
  type        = string
  description = "Target environment (FET/INT/LAB/DEV/QUA/PRD). Empty selects the configured AZDO management environment, or DEV if absent."
  default     = ""

  validation {
    condition     = var.environment == "" || contains(["FET", "INT", "LAB", "DEV", "QUA", "PRD"], var.environment)
    error_message = "environment must be one of: FET, INT, LAB, DEV, QUA, PRD."
  }
}

variable "azdo_org_service_url" {
  type        = string
  description = "Organization containing the DSI-provisioned Azure DevOps project and repository."
  default     = "https://dev.azure.com/novobanco"

  validation {
    condition     = startswith(var.azdo_org_service_url, "https://")
    error_message = "azdo_org_service_url must be an HTTPS URL."
  }
}

variable "environment_library_sync_enabled" {
  type        = bool
  description = "Run scripts/environment_libraries_sync.py for environment artifacts that declare `libraries`. Off by default so plans/tests never call Fabric; env0 enables it per environment (TF_VAR_environment_library_sync_enabled=true). Requires python3 on the runner."
  default     = false
}
