variable "azdo_project_id" {
  type = string
}

variable "name" {
  type = string
}

variable "description" {
  type    = string
  default = "Managed by dda-iac-terraform-azdo. Do not edit manually."
}

variable "key_vault_name" {
  description = "Name of the DSI-managed Key Vault this group links to (kv-bdso-data-csp-{env}-01)."
  type        = string
}

variable "service_endpoint_id" {
  description = "AZDO service connection (azurerm) used by the variable group to authenticate to the Key Vault. Same identity as modules/service_connection for this environment."
  type        = string
}

variable "secret_names" {
  description = "Names of the secrets to expose from the Key Vault. Terraform only registers the *names*; secret *values* are pulled by Azure DevOps at pipeline runtime and never touch Terraform state (SDG_Fabric_Automation.pdf §5: secrets referenced via Key Vault, never in code)."
  type        = list(string)
}

variable "plain_variables" {
  description = "Non-secret variables (e.g. environment name) exposed alongside the Key Vault-linked secrets."
  type        = map(string)
  default     = {}
}

variable "allow_access" {
  description = "Whether all pipelines in the project may use this variable group without per-pipeline authorization. false is the least-privilege default; grant per pipeline instead where practical."
  type        = bool
  default     = false
}
