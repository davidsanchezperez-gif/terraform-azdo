output "environment_id" {
  value = azuredevops_environment.this.id
}

output "environment_name" {
  value = azuredevops_environment.this.name
}

output "has_approval_gate" {
  value = length(var.approvers) > 0
}
