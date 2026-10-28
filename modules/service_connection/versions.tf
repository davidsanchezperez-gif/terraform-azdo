############################################################
# versions.tf (modules/service_connection)
#
# Required in every module that uses azuredevops_* resources --
# see modules/repository/versions.tf for the full rationale. No
# version constraint pinned here; the root module (versions.tf)
# owns that.
############################################################

terraform {
  required_providers {
    azuredevops = {
      source = "microsoft/azuredevops"
    }
  }
}
