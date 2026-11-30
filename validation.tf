resource "terraform_data" "contract" {
  input = {
    project     = local.project_name
    environment = local.environment
  }

  lifecycle {
    precondition {
      condition     = contains(local.config.environments, local.environment)
      error_message = "The selected environment must be declared in the YAML selected by config_path."
    }
    precondition {
      condition = length(local.platform_additional_configs) == 0 || (
        local.project_name == "platform-automation-processing" && contains(["FET", "DEV"], local.environment) &&
        alltrue([
          for env, config in local.platform_additional_configs :
          contains(["FET", "INT", "DEV", "QUA", "PRD"], env) && env != local.environment &&
          config.project.name == local.project_name && toset(config.environments) == toset([env])
        ])
      )
      error_message = "Additional Fabric environments must be valid, distinct Platform Processing configurations loaded from FET or DEV."
    }
    precondition {
      condition = alltrue([
        for artifact in values(local.platform_additional_artifacts) :
        contains(keys(local.workspaces_by_name), artifact.workspace) &&
        (
          artifact.workspace == "GLB ${artifact.target_environment} PLATFORM AUTOMATION${artifact.type == "lakehouse" ? "" : " PROCESSING"}" ||
          (artifact.type == "data_pipeline" && artifact.workspace == "GLB ${artifact.target_environment} PLATFORM AUTOMATION")
        ) &&
        (artifact.type != "notebook" || try(
          local.platform_additional_artifacts["${artifact.target_environment}/${artifact.environment}"].type == "environment" &&
          local.platform_additional_artifacts["${artifact.target_environment}/${artifact.environment}"].workspace == artifact.workspace,
          false
        ))
      ])
      error_message = "Additional Fabric items must target their own environment's workspaces; notebooks must use a Spark Environment in the same workspace."
    }
    precondition {
      condition     = alltrue([for a in local.config.artifacts : contains(keys(local.artifact_phases), a.type)])
      error_message = "Only workspace, lakehouse, warehouse, environment, data_pipeline, notebook and deployment_pipeline artifacts are implemented."
    }
    precondition {
      condition = alltrue([
        for a in local.config.artifacts :
        contains(["workspace", "deployment_pipeline"], a.type) ||
        contains(keys(local.workspaces_by_name), try(a.workspace, ""))
      ])
      error_message = "Every workspace-scoped artifact must reference a declared workspace."
    }
    precondition {
      condition = alltrue([
        for a in try(local.artifacts_by_type["notebook"], []) :
        try(local.artifacts_by_name[a.environment].type == "environment" &&
        local.artifacts_by_name[a.environment].workspace == a.workspace, false)
      ])
      error_message = "Every notebook must reference a Fabric environment in the same workspace."
    }
    precondition {
      condition = alltrue(flatten([
        for a in local.config.artifacts : [
          for dependency in try(a.depends_on, []) :
          try(local.artifact_phases[local.artifacts_by_name[dependency].type] < local.artifact_phases[a.type], false)
        ]
      ]))
      error_message = "depends_on must reference an existing artifact in an earlier phase: workspace -> lakehouse/warehouse -> environment -> data_pipeline -> notebook -> deployment_pipeline. Same-phase, forward and cyclic dependencies are not supported."
    }
    precondition {
      condition = alltrue(flatten([
        for a in try(local.artifacts_by_type["deployment_pipeline"], []) : [
          for stage in a.stages : try(stage.workspace, null) == null ? true : contains(keys(local.workspaces_by_name), stage.workspace)
        ]
      ]))
      error_message = "Deployment stages must reference a declared workspace or omit workspace."
    }
    precondition {
      condition     = local.azdo == null ? true : contains(local.config.environments, local.azdo.management_environment)
      error_message = "azure_devops.management_environment must be declared in environments and owned by exactly one env0 state."
    }
    precondition {
      condition = local.azdo == null ? true : (
        contains(local.azdo.scaffold_parameters.variable_groups, local.azdo.fabric_variable_group) &&
        !contains(keys(try(local.azdo.variable_groups, {})), local.azdo.fabric_variable_group)
      )
      error_message = "fabric_variable_group must be referenced in scaffold_parameters.variable_groups and must not also be declared under variable_groups."
    }
    precondition {
      condition = local.bindings == null ? true : try(
        local.artifacts_by_name[local.bindings.workspace].type == "workspace" &&
        local.artifacts_by_name[local.bindings.lakehouse].type == "lakehouse" &&
        contains(keys(local.workspaces_by_name), local.artifacts_by_name[local.bindings.lakehouse].workspace) &&
        local.artifacts_by_name[local.bindings.environment].type == "environment" &&
        local.artifacts_by_name[local.bindings.environment].workspace == local.bindings.workspace,
        false
      )
      error_message = "fabric_bindings must select a declared processing workspace, a lakehouse in a declared workspace, and an environment in the processing workspace."
    }
    precondition {
      condition = try(local.bindings.deployment_pipeline, null) == null ? true : try(
        local.artifacts_by_name[local.bindings.deployment_pipeline].type == "deployment_pipeline",
        false
      )
      error_message = "fabric_bindings.deployment_pipeline, when supplied, must select a declared deployment pipeline artifact."
    }
    precondition {
      condition = try(local.bindings.data_pipeline, null) == null ? true : try(
        local.artifacts_by_name[local.bindings.data_pipeline].type == "data_pipeline" &&
        local.artifacts_by_name[local.bindings.data_pipeline].workspace == local.bindings.workspace,
        false
      )
      error_message = "fabric_bindings.data_pipeline must select a declared data pipeline in the bound workspace."
    }
    precondition {
      condition = length(distinct([
        for a in local.config.artifacts : lower("${a.type}_${replace(a.name, "/[^a-zA-Z0-9_]/", "_")}")
      ])) == length(local.config.artifacts)
      error_message = "Artifact names must be unique by type after variable-name normalization, ignoring case."
    }
    precondition {
      condition = local.azdo == null ? true : length(distinct([
        for name in keys(local.azdo.pipelines) : lower(replace(name, "/[^a-zA-Z0-9_]/", "_"))
      ])) == length(local.azdo.pipelines)
      error_message = "AZDO pipeline names must be unique after variable-name normalization, ignoring case."
    }
  }
}
