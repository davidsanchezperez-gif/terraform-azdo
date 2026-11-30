output "workspace_ids" {
  description = "IDs of the looked-up (already-existing) workspaces, by name."
  value       = { for k, m in module.workspace : k => m.id }
}

output "workspace_git_mapping" {
  description = "Declared DSI-owned Git mapping, not proof of actual workspace connections. Null branch means no mapping specified."
  value = {
    for name, workspace in local.workspaces_by_name :
    name => workspace.git_integration
    if try(workspace.git_integration, null) != null
  }
}

output "naming_prefix" {
  description = "The <LAYER><ENV><PROJECT> naming prefix computed for this environment (section 6, policy-as-code) — informational, not yet enforced on any resource in this repo."
  value       = local.naming_prefix
}

output "workspace_id" {
  description = "Compatibility output for a single-workspace config; use workspace_ids for multiple workspaces."
  value       = length(module.workspace) == 1 ? one([for m in values(module.workspace) : m.id]) : null
}

output "lakehouse_ids" {
  value = { for name, m in module.lakehouse : name => m.id }
}

output "environment_ids" {
  value = { for name, m in module.environment : name => m.id }
}

output "notebook_ids" {
  value = { for name, m in module.notebook : name => m.id }
}

output "platform_additional_fabric_ids" {
  description = "Fabric IDs for the additional Platform environments, grouped by environment."
  value = {
    for env in keys(local.platform_additional_configs) : env => {
      lakehouse_ids   = { for key, m in module.platform_additional_lakehouse : split("/", key)[1] => m.id if startswith(key, "${env}/") }
      environment_ids = { for key, m in module.platform_additional_environment : split("/", key)[1] => m.id if startswith(key, "${env}/") }
      notebook_ids    = { for key, m in module.platform_additional_notebook : split("/", key)[1] => m.id if startswith(key, "${env}/") }
      data_pipeline_ids = {
        for key, m in module.platform_additional_data_pipeline : split("/", key)[1] => m.id if startswith(key, "${env}/")
      }
    }
  }
}

output "warehouse_ids" {
  value = { for name, m in module.warehouse : name => m.id }
}

output "data_pipeline_ids" {
  value = { for name, m in module.data_pipeline : name => m.id }
}

output "deployment_pipeline_ids" {
  value = { for name, m in module.managed_deployment_pipeline : name => m.id }
}

output "deployment_pipeline_stages" {
  value = { for name, m in module.managed_deployment_pipeline : name => m.stages }
}

output "fabric_variable_group_variables" {
  description = "Generated non-secret variables for the current state's environment; no values from other environment states."
  value       = local.fabric_variables
}

output "azdo_managed_by_this_state" {
  value = local.manage_azdo
}

output "azdo_repository_id" {
  value = local.manage_azdo ? module.azdo["project"].repository_id : null
}

output "azdo_pipeline_ids" {
  value = local.manage_azdo ? module.azdo["project"].pipeline_ids : {}
}

output "azdo_variable_group_ids" {
  value = local.manage_azdo ? module.azdo_variable_groups["project"].ids : {}
}