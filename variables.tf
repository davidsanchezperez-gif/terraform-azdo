variable "environment" {
  description = "Target environment layer: DEV, QUA or PRD. Empty string selects the shared/bootstrap layer."
  type        = string
  default     = ""

  validation {
    condition     = contains(["", "DEV", "QUA", "PRD"], var.environment)
    error_message = "environment must be empty (shared layer), DEV, QUA or PRD."
  }
}

variable "azdo_org_service_url" {
  description = "Azure DevOps organization URL, e.g. https://dev.azure.com/<org>."
  type        = string
  default     = "https://dev.azure.com/novobanco"
}

variable "azdo_project_name" {
  description = "Display name of the existing Azure DevOps project (provisioned by DSI). Not used in API calls: the SPN lacks project-level access, see azdo_project_id."
  type        = string
  default     = "Fabric Workspaces"
}

variable "azdo_project_id" {
  description = "GUID of the existing Azure DevOps project (Project Settings > Overview). Required because the provider validates project_id as a UUID client-side; the project name is rejected."
  type        = string
  default     = "9e815e73-ed22-44ba-8cc5-581b598f83ba"
}

variable "azdo_repository_name" {
  description = "Name of the existing Git repository the SPN has Contributor access to."
  type        = string
  default     = "fabric-glb-automation-sdg"
}

variable "platform_subscription_id" {
  description = "Azure subscription ID stamped on the AzureRM service connection (DSI-supplied). Injected by env0; only used by the environment layers."
  type        = string
  default     = ""
}

variable "azure_tenant_id" {
  description = "Azure tenant ID stamped on the AzureRM service connection (DSI-supplied). Injected by env0; only used by the environment layers."
  type        = string
  default     = ""
}

variable "config_file" {
  description = "Path to the config.yaml that declares the projects to provision."
  type        = string
  default     = "config/config.yaml"
}

variable "shared_agent_pool_name" {
  description = "Name of the shared build-agent pool provisioned by DSI."
  type        = string
  default     = "fabric-default-agent-pool"
}

# variable "default_sonarqube_service_connection" {
#   description = "Default SonarQube service connection used by CI pipelines."
#   type        = string
#   default     = "DDA-sqbe"
# }

variable "service_principal_secrets" {
  description = "Client secrets keyed by project::environment, only for the ServicePrincipal auth scheme. Injected by env0."
  type        = map(string)
  default     = {}
  sensitive   = true
}

variable "additional_tags" {
  description = "Extra tags merged into local.common_tags."
  type        = map(string)
  default     = {}
}
