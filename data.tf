############################################################
# data.tf (root)
#
# This project never creates identities, Key Vaults, networking
# or the AZDO *project* itself — those are DSI Platform-owned
# (SDG_Fabric_Automation.pdf §I.3 "DSI owns the how and the
# where"). It only *references* what DSI already provisioned, and
# does so exclusively through the Azure DevOps API (the
# microsoft/azuredevops provider). This repository has no
# dependency on the hashicorp/azurerm provider and requires no
# direct Azure subscription access at all: DSI is the only party
# that ever talks to Azure directly. The Key Vault a project's
# variable groups reference is passed as a plain name string,
# resolved by Azure DevOps itself at pipeline runtime — Terraform
# never looks it up.
############################################################

# The SPN only has Contributor on this repository, not project-level
# access, so we never resolve the project by name (azuredevops_project
# requires project read permission). Repository lookups are now handled
# in azdo_branches.tf using project_id and repository name from config YAML.

# [OBSOLETE] Legacy data source replaced by azdo_branches.tf:
# data "azuredevops_git_repository" "this" {
#   project_id = var.azdo_project_id
#   name       = var.azdo_repository_name
# }

# data "azuredevops_project" "this" {
#   name = var.azdo_project_name
# }

# Shared build-agent pool provisioned by DSI (commented for testing).
# data "azuredevops_agent_queue" "shared" {
#   project_id = data.azuredevops_project.this.id
#   name       = var.shared_agent_pool_name
# }
