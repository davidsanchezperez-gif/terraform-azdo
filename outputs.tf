# Testing: connectivity to the Azure DevOps repository (repo-level permissions only)
output "azdo_repository_id" {
  description = "Azure DevOps repository ID (connectivity test)."
  value       = data.azuredevops_git_repository.this.id
}

output "azdo_repository_name" {
  description = "Azure DevOps repository name (connectivity test)."
  value       = data.azuredevops_git_repository.this.name
}

# Temporary: confirms the feature branch was created.
output "azdo_feature_branch" {
  description = "Branch the scaffold files are committed to."
  value       = azuredevops_git_repository_branch.feature_fet_1.name
}

# output "repositories" {
#   description = "Repository id/URL per project (shared-layer apply only)."
#   value = {
#     for key, mod in module.repository : key => {
#       repository_id = mod.repository_id
#       remote_url     = mod.remote_url
#       web_url         = mod.web_url
#     }
#   }
# }
#
# output "pipelines" {
#   description = "CI/CD build definition ids per project (shared-layer apply only)."
#   value = {
#     for key, mod in module.pipeline : key => {
#       ci_definition_id = mod.ci_definition_id
#       cd_definition_id  = mod.cd_definition_id
#     }
#   }
# }
