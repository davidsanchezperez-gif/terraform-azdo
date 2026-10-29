output "environment_id" {
  value = data.azuredevops_environment.this.id
}

output "environment_name" {
  value = data.azuredevops_environment.this.name
}

output "authorized_pipelines" {
  description = "Pipeline labels authorized on the environment."
  value       = keys(azuredevops_pipeline_authorization.this)
}
