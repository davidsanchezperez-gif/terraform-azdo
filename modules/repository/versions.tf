############################################################
# versions.tf (modules/repository)
#
# Provider source addresses are resolved per-module in Terraform:
# declaring the source only in the root's versions.tf is not
# enough. Every module that uses azuredevops_* resources must
# declare it here too, otherwise Terraform defaults the
# unqualified "azuredevops" local name to the hashicorp/ namespace
# and fails with "provider registry.terraform.io/hashicorp/
# azuredevops does not exist". No version constraint is pinned
# here on purpose -- the root module (versions.tf) is the single
# place that pins the concrete version.
############################################################

terraform {
  required_providers {
    azuredevops = {
      source = "microsoft/azuredevops"
    }
  }
}
