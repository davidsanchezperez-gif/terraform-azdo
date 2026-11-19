# Root module: instantiates one module per artifact in the selected config,
# grouped by type (local.artifacts_by_type, see locals.tf).
#
# Reminder (proposal sections I.3 / 6B): SDG owns this code, but does NOT
# apply it directly against real environments. The only deployment path is
# PR → DSI review → env0.

module "workspace" {
  source   = "./modules/workspace"
  for_each = local.workspaces_by_name

  # Lookup only — this module never creates a workspace (see modules/workspace/main.tf).
  name                           = each.value.name
  role_assignments               = try(each.value.role_assignments, [])
  skip_capacity_state_validation = try(each.value.skip_capacity_state_validation, false)

  depends_on = [terraform_data.contract]
}

module "azdo" {
  source   = "./modules/azdo"
  for_each = local.manage_azdo ? { project = local.azdo } : {}

  config          = each.value
  generated_files = try(each.value.management.notebook_sources, true) ? local.notebook_sources : {}
  repository_id   = data.azuredevops_git_repository.branch_repository[each.key].id

  depends_on = [module.workspace]
}

module "retired_notebook_source" {
  source = "./modules/retired_notebook_source"
}

moved {
  from = module.azdo["project"].azuredevops_git_repository_file.scaffold["code/notebooks/nb_platform_processing_ingest.py"]
  to   = module.retired_notebook_source.azuredevops_git_repository_file.this
}

module "lakehouse" {
  source   = "./modules/lakehouse"
  for_each = { for a in try(local.artifacts_by_type["lakehouse"], []) : a.name => a }

  name         = each.value.name
  workspace_id = module.workspace[each.value.workspace].id

  depends_on = [module.azdo]
}

module "warehouse" {
  source   = "./modules/warehouse"
  for_each = { for a in try(local.artifacts_by_type["warehouse"], []) : a.name => a }

  name         = each.value.name
  workspace_id = module.workspace[each.value.workspace].id

  depends_on = [module.azdo]
}

module "notebook" {
  source   = "./modules/notebook"
  for_each = { for a in try(local.artifacts_by_type["notebook"], []) : a.name => a }

  name           = each.value.name
  workspace_id   = module.workspace[each.value.workspace].id
  environment_id = module.environment[each.value.environment].id
  source_path    = abspath(each.value.source)

  depends_on = [module.azdo, module.lakehouse, module.warehouse, module.environment, module.data_pipeline]
}

module "data_pipeline" {
  source   = "./modules/data_pipeline"
  for_each = { for a in try(local.artifacts_by_type["data_pipeline"], []) : a.name => a }

  name         = each.value.name
  workspace_id = module.workspace[each.value.workspace].id

  depends_on = [module.azdo, module.lakehouse, module.warehouse, module.environment]
}

module "environment" {
  source   = "./modules/environment"
  for_each = { for a in try(local.artifacts_by_type["environment"], []) : a.name => a }

  name         = each.value.name
  workspace_id = module.workspace[each.value.workspace].id

  depends_on = [module.azdo, module.lakehouse, module.warehouse]
}

module "deployment_pipeline" {
  source = "./modules/retired_deployment_pipeline"
  for_each = local.project_name == "platform-automation-processing" && local.environment == "DEV" ? toset([
    "pl_platform_processing",
    "pl_platform_lakehouse",
  ]) : toset([])
}

moved {
  from = module.deployment_pipeline["pl_data_points_model"]
  to   = module.active_deployment_pipeline["pl_data_points_model"]
}

module "active_deployment_pipeline" {
  source = "./modules/retired_deployment_pipeline"
  for_each = setunion(
    toset([for a in try(local.artifacts_by_type["deployment_pipeline"], []) : a.name if !local.deployment_pipelines_enabled]),
    local.project_name == "platform-automation-processing" && local.environment == "DEV" ? toset([
      "pl_platform_processing_v2",
      "pl_platform_lakehouse_v2",
    ]) : toset([])
  )
}

moved {
  from = module.active_deployment_pipeline["pl_data_points_model"]
  to   = module.managed_deployment_pipeline["pl_data_points_model"]
}

module "managed_deployment_pipeline" {
  source   = "./modules/deployment_pipeline"
  for_each = { for a in try(local.artifacts_by_type["deployment_pipeline"], []) : a.name => a if local.deployment_pipelines_enabled }

  name        = each.value.name
  description = try(each.value.description, "")
  principal   = try(each.value.principal, null)
  admins      = try(each.value.admins, [])
  stages = [
    for stage in each.value.stages : {
      display_name = stage.display_name
      description  = stage.description
      is_public    = stage.is_public
      workspace_id = try(module.workspace[stage.workspace].id, null)
    }
  ]

  depends_on = [module.azdo, module.lakehouse, module.warehouse, module.environment, module.data_pipeline, module.notebook]
}

# Keep workspace assignment outside this isolated pipeline test.
resource "fabric_deployment_pipeline" "creation_test" {
  for_each = try(local.config.deployment_pipeline_creation_test, null) == null ? {} : {
    processing = local.config.deployment_pipeline_creation_test
  }

  display_name = each.value.name
  description  = each.value.description
  stages       = each.value.stages

  depends_on = [terraform_data.contract]

  lifecycle {
    prevent_destroy = true
    precondition {
      condition     = length(each.value.stages) == 2
      error_message = "The isolated deployment pipeline creation test requires exactly two stages."
    }
    precondition {
      condition = alltrue([
        for stage in each.value.stages :
        try(stage.workspace, null) == null && try(stage.workspace_id, null) == null
      ])
      error_message = "The isolated deployment pipeline creation test must not assign workspaces."
    }
  }

}

moved {
  from = fabric_deployment_pipeline_role_assignment.creation_test_admin["processing"]
  to   = fabric_deployment_pipeline_role_assignment.creation_test_admin["User:d8bd2c0a-6023-4000-a0e9-7a1914bafc49"]
}

resource "fabric_deployment_pipeline_role_assignment" "creation_test_admin" {
  for_each = {
    for admin in try(local.config.deployment_pipeline_creation_test.admins, []) :
    "${admin.type}:${lower(admin.id)}" => admin
  }

  deployment_pipeline_id = fabric_deployment_pipeline.creation_test["processing"].id
  principal              = each.value
  role                   = "Admin"

  lifecycle {
    prevent_destroy = true
  }
}
