output "ci_definition_id" {
  value = azuredevops_build_definition.ci.id
}

output "cd_definition_id" {
  value = azuredevops_build_definition.cd.id
}
