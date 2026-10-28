output "repository_id" {
  value = data.azuredevops_git_repository.this.id
}

output "repository_name" {
  value = data.azuredevops_git_repository.this.name
}

output "remote_url" {
  value = data.azuredevops_git_repository.this.remote_url
}

output "web_url" {
  value = data.azuredevops_git_repository.this.web_url
}

output "default_branch" {
  value = var.default_branch
}
