output "prefix" {
  description = "Computed name prefix, e.g. dda-enr-refdata or dda-enr-refdata-dev."
  value       = local.prefix
}

output "project_slug" {
  value = local.project_slug
}

output "contributor_group_style_id" {
  description = "GAZDTFAB_<LAYER><ENV><PROJECT>-style identifier, for cross-referencing with the Fabric-side RBAC groups in audits."
  value       = local.contributor_group_style_id
}

output "tags" {
  description = "Standard tag/metadata map to attach to every AZDO artifact this repo creates."
  value       = local.tags
}
