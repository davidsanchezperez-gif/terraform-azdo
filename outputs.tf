# Testing: connectivity to the Azure DevOps repository (repo-level permissions only)
output "azdo_repository_id" {
  description = "Azure DevOps repository ID (connectivity test)."
  value       = data.azuredevops_git_repository.this.id
}

output "azdo_repository_name" {
  description = "Azure DevOps repository name (connectivity test)."
  value       = data.azuredevops_git_repository.this.name
}

# Temporary: confirms the feature branch and devops/ folder were created.
output "azdo_feature_branch" {
  description = "Branch created for the devops/ folder test."
  value       = azuredevops_git_repository_branch.feature_fet_1.name
}

output "azdo_devops_folder_path" {
  description = "File path committed to mark the devops/ folder."
  value       = azuredevops_git_repository_file.devops_folder.file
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
#
# output "environments" {
#   description = "AZDO Environment id/name per (project, environment) pair, plus whether it carries an approval gate (per-environment-layer apply only)."
#   value = {
#     for key, mod in module.environment : key => {
#       environment_id     = mod.environment_id
#       environment_name    = mod.environment_name
#       has_approval_gate    = mod.has_approval_gate
#     }
#   }
# }
#
# output "service_connections" {
#   description = "Service connection id per (project, environment) pair (per-environment-layer apply only). Never exposes credentials."
#   value = {
#     for key, mod in module.service_connection : key => mod.service_endpoint_id
#   }
# }
