############################################################
# modules/variable_group
#
# Key Vault-linked variable group: Terraform declares *which*
# secrets a pipeline may read by name; Azure DevOps resolves the
# actual values from Key Vault at run time. No secret value is
# ever read into Terraform state (SDG_Fabric_Automation.pdf §5).
#
# [TO CONFIRM / KNOWN RISK] The upstream provider has an open issue
# where creating this Key Vault-linked variable group can fail with
# "Failed to generate an OIDC token for service principal" when
# var.service_endpoint_id points at a WorkloadIdentityFederation
# (OIDC) service connection -- see microsoft/terraform-provider-
# azuredevops#1069 (still open at the time of writing). This repo's
# default (modules/service_connection, config.yaml
# service_connection.auth_scheme = "WorkloadIdentityFederation") is
# preferred for §5's "no long-lived secret" goal, but if this
# resource fails with that error the documented workaround is a
# PAT/SPN-secret-authenticated service connection for the specific
# environment's variable_group linkage. See docs/DECISIONS_LOG.md
# D-09.
############################################################

resource "azuredevops_variable_group" "this" {
  project_id   = var.azdo_project_id
  name         = var.name
  description  = var.description
  allow_access = var.allow_access

  key_vault {
    name                = var.key_vault_name
    service_endpoint_id = var.service_endpoint_id
  }

  dynamic "variable" {
    for_each = var.secret_names
    content {
      name         = variable.value
      is_secret    = true # value resolved from the linked Key Vault, never set here
      content_type = "secret"
    }
  }

  dynamic "variable" {
    for_each = var.plain_variables
    content {
      name  = variable.key
      value = variable.value
    }
  }
}
