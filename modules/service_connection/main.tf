############################################################
# modules/service_connection
#
# One SPN per environment (SDG_Fabric_Automation.pdf §5 "One
# identity per environment"). OIDC/workload identity federation
# is the preferred scheme, eliminating persistent secrets;
# service-principal-with-secret is the fallback, and even then
# the secret value is only ever supplied out-of-band by the
# orchestrator (never written to this repo or to .tfvars).
#
# NOTE on the resource name: azuredevops_serviceendpoint_azurerm
# belongs entirely to the microsoft/azuredevops provider (see
# versions.tf) -- it just creates an Azure DevOps object of *type*
# "azurerm" (an AzureRM service connection, as seen in the AZDO
# UI). Despite the name, applying this resource does not require
# the hashicorp/azurerm provider or any direct Azure subscription
# access: every attribute below is metadata handed to the Azure
# DevOps API, supplied by DSI, who owns the actual Azure side.
############################################################

resource "azuredevops_serviceendpoint_azurerm" "this" {
  project_id            = var.azdo_project_id
  service_endpoint_name = var.service_connection_name
  description             = var.description

  azurerm_spn_tenantid      = var.azure_tenant_id
  azurerm_subscription_id   = var.azure_subscription_id
  azurerm_subscription_name = var.azure_subscription_name

  service_endpoint_authentication_scheme = var.auth_scheme

  # WorkloadIdentityFederation: AZDO issues the federated
  # credential and trusts Entra ID directly -- no secret exists to
  # manage. ServicePrincipal: credential resolved at apply time by
  # the orchestrator from Key Vault, passed only as an in-memory
  # variable, never persisted in this repository.
  credentials {
    serviceprincipalid  = var.service_principal_client_id
    serviceprincipalkey = var.auth_scheme == "ServicePrincipal" ? var.service_principal_client_secret : null
  }

  lifecycle {
    ignore_changes = [
      # AZDO rotates the WIF federation subject/issuer bookkeeping
      # internally; avoid perpetual diffs unrelated to intent.
      credentials,
    ]
  }
}
