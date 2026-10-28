variable "azdo_project_id" {
  type = string
}

variable "service_connection_name" {
  type = string
}

variable "azure_subscription_id" {
  type = string
}

variable "azure_subscription_name" {
  type = string
}

variable "azure_tenant_id" {
  type = string
}

variable "service_principal_client_id" {
  description = "Client ID of the DSI-managed SPN for this environment. The client *secret* is never handled by Terraform -- see auth_scheme."
  type        = string
}

variable "auth_scheme" {
  description = "\"WorkloadIdentityFederation\" (preferred, §5 'Federated authentication preferred') or \"ServicePrincipal\" (fallback, secret resolved from Key Vault by the orchestrator at apply time, never stored in state or code)."
  type        = string
  default     = "WorkloadIdentityFederation"

  validation {
    condition     = contains(["WorkloadIdentityFederation", "ServicePrincipal"], var.auth_scheme)
    error_message = "auth_scheme must be WorkloadIdentityFederation or ServicePrincipal."
  }
}

variable "service_principal_client_secret" {
  description = "Only used when auth_scheme = ServicePrincipal. Must be passed via a TF_VAR_ environment variable injected by the orchestrator from Key Vault -- never written to a .tfvars file. Null under the (preferred) WorkloadIdentityFederation scheme."
  type        = string
  default     = null
  sensitive   = true
}

variable "description" {
  type    = string
  default = "Managed by dda-iac-terraform-azdo. Do not edit manually."
}

variable "tags" {
  description = "Standard tag/metadata map from modules/naming. The azurerm service-endpoint resource has no native tagging attribute today; kept for interface consistency across modules and as a one-line hook if the provider adds support."
  type        = map(string)
  default     = {}
}
