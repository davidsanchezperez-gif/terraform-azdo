############################################################
# modules/environment
#
# AZDO Environment object. For PRD (or any environment.approvers
# is non-empty), a named-approver check is attached -- the
# technical materialization of "Production approval" in the RACI
# (SDG_Fabric_Automation.pdf §4) and of production prerequisite
# #6 in §6C.2 ("Approved orchestrator/deployment-gate production
# gate, dedicated named approvers").
############################################################

resource "azuredevops_environment" "this" {
  project_id  = var.azdo_project_id
  name        = var.name
  description = var.description
}

resource "azuredevops_check_approval" "gate" {
  count = length(var.approvers) > 0 ? 1 : 0

  project_id           = var.azdo_project_id
  target_resource_id   = azuredevops_environment.this.id
  target_resource_type = "environment"

  requester_can_approve = false # four-eyes: requester of the deployment cannot approve their own gate
  minimum_required_approvers = var.min_approvers
  # [TO CONFIRM] var.approvers (from config.yaml environments.<ENV>.
  # approvers) must be real Azure DevOps/Azure AD identity descriptors
  # or object IDs, not email addresses -- Azure DevOps does not
  # resolve a plain email string into an approver identity for this
  # argument. Resolving DSI's named approvers to their real
  # descriptor/object ID is a DSI Platform lookup; see
  # docs/DECISIONS_LOG.md D-10 and config/examples/config.yaml.
  approvers                    = var.approvers
  instructions                 = var.instructions
  timeout                      = 43200 # minutes (30 days), [TO CONFIRM against the bank's Change lead-time policy]
}
