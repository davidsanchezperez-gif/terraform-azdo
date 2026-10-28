############################################################
# modules/naming
#
# Single place that turns (layer, project, environment) into
# every name this repo needs, so a naming-convention change is a
# one-module edit instead of a repo-wide find/replace. Mirrors
# the <LAYER><ENV><PROJECT> convention used for the Fabric-side
# GAZDTFAB_<LAYER><ENV><PROJECT>_CONTRIBUTOR groups
# (SDG_Fabric_Automation.pdf §5), adapted to Azure DevOps object
# naming (kebab-case, AZDO forbids most special characters).
############################################################

locals {
  project_slug = replace(lower(var.project_key), "_", "-")
  layer_slug   = replace(lower(var.layer), "_", "-")
  env_slug     = lower(var.environment)

  # e.g. "dda-enr-refdata" (shared/bootstrap) or
  #      "dda-enr-refdata-dev" (environment-scoped)
  prefix = var.environment == "" ? "${local.layer_slug}-${local.project_slug}" : "${local.layer_slug}-${local.project_slug}-${local.env_slug}"

  # Contributor-group-style identifier, kept consistent with the
  # Fabric-side convention for cross-referencing in audits:
  # GAZDTFAB_<LAYER><ENV><PROJECT>
  contributor_group_style_id = upper("GAZDTFAB_${local.layer_slug}${local.env_slug}${local.project_slug}")

  tags = merge(var.common_tags, {
    "layer"       = local.layer_slug
    "project"     = local.project_slug
    "environment" = local.env_slug != "" ? local.env_slug : "shared"
  })
}
