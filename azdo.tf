locals {
  bindings = try(local.azdo.fabric_bindings, null)
  template_variables = local.bindings == null ? {} : {
    "${lower(local.environment)}WorkspaceId"              = module.workspace[local.bindings.workspace].id
    "${lower(local.environment)}WorkspaceName"            = local.bindings.workspace
    "${lower(local.environment)}LakehouseId"              = module.lakehouse[local.bindings.lakehouse].id
    "${lower(local.environment)}LakehouseWorkspaceId"     = module.workspace[local.artifacts_by_name[local.bindings.lakehouse].workspace].id
    "${lower(local.environment)}LakehouseWorkspaceName"   = local.artifacts_by_name[local.bindings.lakehouse].workspace
    "${lower(local.environment)}lakehouseName"            = local.bindings.lakehouse
    lakehouseName                                         = local.bindings.lakehouse
    environmentName                                       = local.bindings.environment
    "${lower(local.environment)}EnvironmentId"            = module.environment[local.bindings.environment].id
    "${lower(local.environment)}EnvironmentName"          = local.bindings.environment
    "${lower(local.environment)}EnvironmentWorkspaceId"   = module.workspace[local.bindings.workspace].id
    "${lower(local.environment)}EnvironmentWorkspaceName" = local.bindings.workspace
  }
  deployment_pipeline_variables = try(local.bindings.deployment_pipeline, null) == null || !local.deployment_pipelines_enabled ? {} : {
    pipelineName                                        = local.bindings.deployment_pipeline
    "${lower(local.environment)}DeploymentPipelineId"   = module.managed_deployment_pipeline[local.bindings.deployment_pipeline].id
    "${lower(local.environment)}DeploymentPipelineName" = local.bindings.deployment_pipeline
  }
  lakehouse_pipeline_variables = try(local.bindings.data_pipeline, null) == null ? {} : {
    LakehousePipelineName                                  = local.bindings.data_pipeline
    "${lower(local.environment)}LakehousePipelineId"       = module.data_pipeline[local.bindings.data_pipeline].id
    "${lower(local.environment)}LakehousePipelineName"     = local.bindings.data_pipeline
    "${lower(local.environment)}DataPipelineId"            = module.data_pipeline[local.bindings.data_pipeline].id
    "${lower(local.environment)}DataPipelineName"          = local.bindings.data_pipeline
    "${lower(local.environment)}DataPipelineWorkspaceId"   = module.workspace[local.bindings.workspace].id
    "${lower(local.environment)}DataPipelineWorkspaceName" = local.bindings.workspace
  }
  artifact_inventory = merge(
    { for name, m in module.workspace : name => { id = m.id, name = m.name, kind = "workspace", label = "Workspace", workspace = null } },
    { for name, m in module.lakehouse : name => { id = m.id, name = m.name, kind = "lakehouse", label = "Lakehouse", workspace = local.artifacts_by_name[name].workspace } },
    { for name, m in module.warehouse : name => { id = m.id, name = m.name, kind = "warehouse", label = "Warehouse", workspace = local.artifacts_by_name[name].workspace } },
    { for name, m in module.environment : name => { id = m.id, name = m.name, kind = "environment", label = "Environment", workspace = local.artifacts_by_name[name].workspace } },
    { for name, m in module.data_pipeline : name => { id = m.id, name = m.name, kind = "data_pipeline", label = "DataPipeline", workspace = local.artifacts_by_name[name].workspace } },
    { for name, m in module.notebook : name => { id = m.id, name = m.name, kind = "notebook", label = "Notebook", workspace = local.artifacts_by_name[name].workspace } },
    { for name, m in module.managed_deployment_pipeline : name => { id = m.id, name = m.name, kind = "deployment_pipeline", label = "DeploymentPipeline", workspace = null } }
  )
  artifact_variables = merge({}, [
    for name, artifact in local.artifact_inventory : merge(
      {
        "${artifact.kind}_${replace(name, "/[^a-zA-Z0-9_]/", "_")}_id"                              = artifact.id
        "${artifact.kind}_${replace(name, "/[^a-zA-Z0-9_]/", "_")}_name"                            = artifact.name
        "${lower(local.environment)}${artifact.label}_${replace(name, "/[^a-zA-Z0-9_]/", "_")}Id"   = artifact.id
        "${lower(local.environment)}${artifact.label}_${replace(name, "/[^a-zA-Z0-9_]/", "_")}Name" = artifact.name
      },
      artifact.workspace == null ? {} : {
        "${artifact.kind}_${replace(name, "/[^a-zA-Z0-9_]/", "_")}_workspace_id"                             = module.workspace[artifact.workspace].id
        "${artifact.kind}_${replace(name, "/[^a-zA-Z0-9_]/", "_")}_workspace_name"                           = artifact.workspace
        "${lower(local.environment)}${artifact.label}_${replace(name, "/[^a-zA-Z0-9_]/", "_")}WorkspaceId"   = module.workspace[artifact.workspace].id
        "${lower(local.environment)}${artifact.label}_${replace(name, "/[^a-zA-Z0-9_]/", "_")}WorkspaceName" = artifact.workspace
      }
    )
  ]...)
  workspace_capacity_variables = merge({}, [
    for name, m in module.workspace : m.capacity_id == null ? {} : {
      "workspace_${replace(name, "/[^a-zA-Z0-9_]/", "_")}_capacity_id"                          = m.capacity_id
      "${lower(local.environment)}Workspace_${replace(name, "/[^a-zA-Z0-9_]/", "_")}CapacityId" = m.capacity_id
    }
  ]...)
  notebook_environment_variables = merge({}, [
    for a in try(local.artifacts_by_type["notebook"], []) : {
      "notebook_${replace(a.name, "/[^a-zA-Z0-9_]/", "_")}_environment_id"                            = module.environment[a.environment].id
      "notebook_${replace(a.name, "/[^a-zA-Z0-9_]/", "_")}_environment_name"                          = a.environment
      "${lower(local.environment)}Notebook_${replace(a.name, "/[^a-zA-Z0-9_]/", "_")}EnvironmentId"   = module.environment[a.environment].id
      "${lower(local.environment)}Notebook_${replace(a.name, "/[^a-zA-Z0-9_]/", "_")}EnvironmentName" = a.environment
    }
  ]...)
  deployment_stage_variables = merge({}, flatten([
    for name, m in module.managed_deployment_pipeline : [
      for index, stage in m.stages : merge(
        {
          "deployment_pipeline_${replace(name, "/[^a-zA-Z0-9_]/", "_")}_stage_${index + 1}_id"                          = stage.id
          "deployment_pipeline_${replace(name, "/[^a-zA-Z0-9_]/", "_")}_stage_${index + 1}_name"                        = stage.display_name
          "deployment_pipeline_${replace(name, "/[^a-zA-Z0-9_]/", "_")}_stage_${index + 1}_is_public"                   = tostring(stage.is_public)
          "${lower(local.environment)}DeploymentPipeline_${replace(name, "/[^a-zA-Z0-9_]/", "_")}Stage${index + 1}Id"   = stage.id
          "${lower(local.environment)}DeploymentPipeline_${replace(name, "/[^a-zA-Z0-9_]/", "_")}Stage${index + 1}Name" = stage.display_name
        },
        try(local.artifacts_by_name[name].stages[index].workspace, null) == null ? {} : {
          "deployment_pipeline_${replace(name, "/[^a-zA-Z0-9_]/", "_")}_stage_${index + 1}_workspace_id"                         = stage.workspace_id
          "deployment_pipeline_${replace(name, "/[^a-zA-Z0-9_]/", "_")}_stage_${index + 1}_workspace_name"                       = local.artifacts_by_name[name].stages[index].workspace
          "${lower(local.environment)}DeploymentPipeline_${replace(name, "/[^a-zA-Z0-9_]/", "_")}Stage${index + 1}WorkspaceId"   = stage.workspace_id
          "${lower(local.environment)}DeploymentPipeline_${replace(name, "/[^a-zA-Z0-9_]/", "_")}Stage${index + 1}WorkspaceName" = local.artifacts_by_name[name].stages[index].workspace
        }
      )
    ]
  ])...)
  azdo_variables = local.manage_azdo ? merge(
    {
      azdoProjectId              = local.azdo.project_id
      azdoRepositoryId           = module.azdo["project"].repository_id
      azdoRepositoryName         = local.azdo.repository.name
      azdoDefaultBranch          = local.azdo.repository.default_branch
      azdoScaffoldBranch         = module.azdo["project"].scaffold_branch
      agentPoolName              = local.azdo.scaffold_parameters.agent_pool
      approvalEnvironmentName    = local.azdo.scaffold_parameters.approval_environment
      buildPipelineName          = local.azdo.scaffold_parameters.build_pipeline_name
      sonarServiceConnectionName = local.azdo.scaffold_parameters.sonar_service_connection
      keyVaultUrl                = local.azdo.scaffold_parameters.key_vault_url
      templateProjectName        = local.azdo.scaffold_parameters.template_project_name
      templateRepositoryName     = local.azdo.scaffold_parameters.template_repository_name
      templateRepositoryRef      = try(local.azdo.scaffold_parameters.template_repository_ref, "refs/heads/main")
    },
    merge({}, [
      for name, id in module.azdo["project"].pipeline_ids : {
        "azdo_pipeline_${replace(name, "/[^a-zA-Z0-9_]/", "_")}_id"                            = tostring(id)
        "azdo_pipeline_${replace(name, "/[^a-zA-Z0-9_]/", "_")}_name"                          = name
        "${lower(local.environment)}AzdoPipeline_${replace(name, "/[^a-zA-Z0-9_]/", "_")}Id"   = tostring(id)
        "${lower(local.environment)}AzdoPipeline_${replace(name, "/[^a-zA-Z0-9_]/", "_")}Name" = name
      }
    ]...)
  ) : {}
  fabric_variables = merge(
    {
      project_name = local.project_name
      environment  = local.environment
      projectName  = local.project_name
      projectLayer = local.layer
    },
    local.artifact_variables,
    local.workspace_capacity_variables,
    local.notebook_environment_variables,
    local.deployment_stage_variables,
    local.azdo_variables,
    local.template_variables,
    local.deployment_pipeline_variables,
    local.lakehouse_pipeline_variables
  )

  notebook_git_files = merge({}, [
    for a in try(local.artifacts_by_type["notebook"], []) : {
      "fabric/${a.name}.Notebook/notebook-content.py" = replace(
        replace(file(abspath(a.source)), "{{ .EnvironmentID }}", module.environment[a.environment].id),
        "{{ .WorkspaceID }}", module.workspace[a.workspace].id
      )
      "fabric/${a.name}.Notebook/.platform" = jsonencode({
        "$schema" = "https://developer.microsoft.com/json-schemas/fabric/gitIntegration/platformProperties/2.0.0/schema.json"
        metadata = {
          type        = "Notebook"
          displayName = a.name
        }
        config = {
          version   = "2.0"
          logicalId = uuidv5("url", "${local.project_name}/${a.workspace}/${a.name}")
        }
      })
    }
  ]...)
}

# Step 5: publish the same sources used by fabric_notebook, with the actual
# workspace/environment IDs. No updateFromGit operation competes with Terraform.
resource "azuredevops_git_repository_file" "notebook" {
  for_each = local.manage_azdo && try(local.azdo.management.notebook_files, true) ? local.notebook_git_files : {}

  repository_id       = module.azdo["project"].repository_id
  branch              = module.azdo["project"].scaffold_branch
  file                = each.key
  content             = each.value
  commit_message      = "chore: provision Fabric notebook ${each.key}"
  overwrite_on_create = false

  depends_on = [module.notebook]

  lifecycle {
    prevent_destroy = true
    ignore_changes  = [commit_message]
  }
}

module "azdo_variable_groups" {
  source   = "./modules/azdo_variable_groups"
  for_each = local.manage_azdo ? { project = local.azdo } : {}

  project_id = each.value.project_id
  groups = merge(
    try(each.value.variable_groups, {}),
    {
      (each.value.fabric_variable_group) = {
        variables = local.fabric_variables
      }
    }
  )
  referenced_groups        = toset(each.value.scaffold_parameters.variable_groups)
  pipeline_ids             = module.azdo[each.key].pipeline_ids
  manage_groups            = try(each.value.management.variable_groups, true)
  authorize_managed_groups = try(each.value.management.variable_group_authorizations, true)
  authorize_shared_groups  = try(each.value.management.shared_variable_group_authorizations, false)

  depends_on = [
    module.workspace, module.azdo, module.lakehouse, module.warehouse,
    module.environment, module.data_pipeline, module.notebook,
    module.managed_deployment_pipeline, azuredevops_git_repository_file.notebook
  ]
}

# Wheels are not built nor committed through the scaffold: the FET Spark
# Environment consumes the pre-built wheels from the central OneLake store
# (modules/environment -> scripts/environment_libraries_sync.py).
