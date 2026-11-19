output "repository_id" {
  value = data.azuredevops_git_repository.this.id
}

output "scaffold_branch" {
  value = "refs/heads/${var.config.repository.scaffold.branch}"
}

output "managed_branch_names" {
  value = toset(keys(azuredevops_git_repository_branch.project))
}

output "branch_policies_managed" {
  value = local.manage_policy
}

output "pipeline_ids" {
  value = local.pipeline_ids
}

output "scaffold_paths" {
  value = toset(keys(azuredevops_git_repository_file.scaffold))
}

output "pipeline_queue_status" {
  value = merge(
    { for name, pipeline in azuredevops_build_definition.this : name => pipeline.queue_status },
    { for name, pipeline in data.azuredevops_build_definition.existing : name => pipeline.queue_status }
  )
}
