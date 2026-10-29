############################################################
# modules/environment
#
# References an AZDO Environment that ALREADY exists and authorizes
# pipelines to use it. It never creates the Environment or attaches
# approval checks: the environments are shared approver groups
# (e.g. fabric-approval-csp, fabric-approval-fcc) owned and managed
# outside this repository, one group serving many repositories
# (demo feedback 2026-10-27, docs/DECISIONS_LOG.md D-11).
#
# What a new repository needs is for its release pipeline to be
# allowed to run against that environment, so the approval gate
# applies to it without a manual "Permit" click.
############################################################

data "azuredevops_environment" "this" {
  project_id = var.azdo_project_id
  name       = var.name
}

resource "azuredevops_pipeline_authorization" "this" {
  for_each = var.pipeline_ids

  project_id  = var.azdo_project_id
  resource_id = data.azuredevops_environment.this.id
  type        = "environment"
  pipeline_id = each.value
}
