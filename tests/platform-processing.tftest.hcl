mock_provider "fabric" {
  mock_data "fabric_workspace" {
    defaults = {
      id          = "11111111-1111-4111-8111-111111111111"
      capacity_id = "77777777-7777-4777-8777-777777777777"
    }
  }
  mock_resource "fabric_environment" {
    defaults = { id = "22222222-2222-4222-8222-222222222222" }
  }
  mock_resource "fabric_deployment_pipeline" {
    defaults = { id = "66666666-6666-4666-8666-666666666666" }
  }
}

mock_provider "azuredevops" {
  mock_data "azuredevops_git_repository" {
    defaults = { id = "33333333-3333-4333-8333-333333333333" }
  }
  mock_data "azuredevops_variable_group" {
    defaults = { id = "200" }
  }
  mock_resource "azuredevops_build_definition" {
    defaults = { id = "300" }
  }
}

run "empty_state_platform_bootstrap" {
  state_key = "platform-empty-state"
  command   = apply
  assert {
    condition = (
      length(local.azdo_existing_branches) == 0 &&
      module.azdo["project"].managed_branch_names == toset(["feature/fet-1"]) &&
      !module.azdo["project"].branch_policies_managed &&
      length(azuredevops_git_repository_file.notebook) == 0 &&
      length(output.workspace_ids) == 10 &&
      length(output.azdo_pipeline_ids) == 3 &&
      length(output.azdo_variable_group_ids) == 2 &&
      local.environment == "FET" &&
      local.azdo.management_environment == "FET" &&
      keys(output.lakehouse_ids) == ["lh_platform_processing"] &&
      keys(output.environment_ids) == ["envrt_platform_processing_spark"] &&
      keys(output.notebook_ids) == ["nb_platform_processing_ingest"] &&
      keys(output.platform_additional_fabric_ids) == ["DEV", "INT", "PRD", "QUA"] &&
      alltrue([
        for items in values(output.platform_additional_fabric_ids) :
        keys(items.lakehouse_ids) == ["lh_platform_processing"] &&
        keys(items.environment_ids) == ["envrt_platform_processing_spark"] &&
        keys(items.notebook_ids) == ["nb_platform_processing_ingest"]
      ])
    )
    error_message = "A single empty-state apply must provision all configured Platform artifacts without managing develop."
  }
}

run "empty_state_repeat_plan" {
  state_key = "platform-empty-state"
  command   = plan
  assert {
    condition = (
      module.azdo["project"].managed_branch_names == toset(["feature/fet-1"]) &&
      length(local.azdo_existing_branches) == 0 &&
      output.lakehouse_ids == run.empty_state_platform_bootstrap.lakehouse_ids &&
      output.environment_ids == run.empty_state_platform_bootstrap.environment_ids &&
      output.notebook_ids == run.empty_state_platform_bootstrap.notebook_ids &&
      output.platform_additional_fabric_ids == run.empty_state_platform_bootstrap.platform_additional_fabric_ids
    )
    error_message = "A repeated Platform plan must preserve artifact IDs and leave develop unmanaged."
  }
}

run "legacy_notebook_source_state" {
  state_key = "notebook-source-retirement"
  command   = apply
  module {
    source = "./tests/fixtures/legacy-notebook-source"
  }
  assert {
    condition     = contains(module.azdo["project"].scaffold_paths, "code/notebooks/nb_platform_processing_ingest.py")
    error_message = "The migration fixture must track the old generated source at its original scaffold address."
  }
}

run "retire_notebook_source_plan" {
  state_key = "notebook-source-retirement"
  command   = plan
  assert {
    condition = (
      alltrue([for path in module.azdo["project"].scaffold_paths : !startswith(path, "code/")]) &&
      contains(module.azdo["project"].scaffold_paths, "devops/azdo-fabric-main-build.yml") &&
      contains(module.azdo["project"].scaffold_paths, "fabric/.gitkeep")
    )
    error_message = "The plan must release the protected notebook copy without destruction and preserve the rest of the scaffold."
  }
}

run "retire_notebook_source_apply" {
  state_key = "notebook-source-retirement"
  command   = apply
  assert {
    condition = (
      alltrue([for path in module.azdo["project"].scaffold_paths : !startswith(path, "code/")]) &&
      keys(output.notebook_ids) == ["nb_platform_processing_ingest"] &&
      length(output.azdo_pipeline_ids) == 3 &&
      length(output.azdo_variable_group_ids) == 2
    )
    error_message = "Retirement must preserve the Fabric notebook, AZDO pipelines and groups without managing code/ files."
  }
}

run "retired_notebook_source_repeat_plan" {
  state_key = "notebook-source-retirement"
  command   = plan
  assert {
    condition     = alltrue([for path in module.azdo["project"].scaffold_paths : !startswith(path, "code/")])
    error_message = "Subsequent plans must not recreate code/."
  }
}

run "shared_pipeline_admin_list" {
  state_key = "shared-pipeline-admins"
  command   = apply
  module {
    source = "./modules/deployment_pipeline"
  }
  variables {
    name = "pl_admin_list_test"
    stages = [
      { display_name = "DEV", description = "", is_public = false },
      { display_name = "QUA", description = "", is_public = false },
    ]
    admins = [
      { id = "11111111-1111-4111-8111-111111111111", type = "User" },
      { id = "22222222-2222-4222-8222-222222222222", type = "Group" },
    ]
  }
  assert {
    condition = (
      length(fabric_deployment_pipeline_role_assignment.admin) == 0 &&
      toset(keys(fabric_deployment_pipeline_role_assignment.admins)) == toset([
        "User:11111111-1111-4111-8111-111111111111",
        "Group:22222222-2222-4222-8222-222222222222",
      ]) &&
      alltrue([
        for grant in values(fabric_deployment_pipeline_role_assignment.admins) :
        grant.deployment_pipeline_id == output.id && grant.role == "Admin"
      ])
    )
    error_message = "The shared module must grant each listed identity Admin without creating a legacy singleton grant."
  }
}

run "shared_pipeline_admin_list_reordered" {
  state_key = "shared-pipeline-admins"
  command   = plan
  module {
    source = "./modules/deployment_pipeline"
  }
  variables {
    name = "pl_admin_list_test"
    stages = [
      { display_name = "DEV", description = "", is_public = false },
      { display_name = "QUA", description = "", is_public = false },
    ]
    admins = [
      { id = "22222222-2222-4222-8222-222222222222", type = "Group" },
      { id = "11111111-1111-4111-8111-111111111111", type = "User" },
    ]
  }
  assert {
    condition     = output.id == run.shared_pipeline_admin_list.id
    error_message = "Reordering admins must preserve the pipeline and protected identity-keyed role assignments."
  }
}

run "legacy_pipeline_state" {
  state_key = "pipeline-retirement"
  command   = apply
  module {
    source = "./tests/fixtures/legacy-pipelines"
  }
}

run "legacy_pipeline_retirement_plan" {
  state_key = "pipeline-retirement"
  command   = plan
}

run "retire_all_pipelines_and_deploy_remaining_resources" {
  state_key = "pipeline-retirement"
  command   = apply
  assert {
    condition = (
      toset(keys(module.deployment_pipeline)) == toset(["pl_platform_lakehouse", "pl_platform_processing"]) &&
      toset(keys(module.active_deployment_pipeline)) == toset(["pl_platform_lakehouse_v2", "pl_platform_processing_v2"]) &&
      length(output.deployment_pipeline_ids) == 0 &&
      length(output.deployment_pipeline_stages) == 0 &&
      length(output.lakehouse_ids) == 1 &&
      length(output.notebook_ids) == 1 &&
      length(output.azdo_pipeline_ids) == 3 &&
      length(output.azdo_variable_group_ids) == 2
    )
    error_message = "Pipeline retirement must leave the remaining Fabric and Azure DevOps resources enabled."
  }
}

run "legacy_sdg_branch_state" {
  state_key = "platform-dev"
  command   = apply
  module {
    source = "./tests/fixtures/legacy-branches"
  }
  override_resource {
    target = module.azdo["project"].azuredevops_git_repository_branch.managed["develop"]
    values = { id = "99f00e3b-5c51-47ad-9de0-8e8ca6a53475:develop" }
  }
  override_resource {
    target = module.azdo["project"].azuredevops_git_repository_branch.managed["feature/fet-1"]
    values = { id = "99f00e3b-5c51-47ad-9de0-8e8ca6a53475:feature/fet-1" }
  }
}

run "legacy_sdg_to_platform_plan" {
  state_key = "platform-dev"
  command   = plan
  assert {
    condition = (
      data.azuredevops_git_repository.branch_repository["project"].id == "33333333-3333-4333-8333-333333333333" &&
      length(local.azdo_existing_branches) == 0 &&
      module.azdo["project"].managed_branch_names == toset(["feature/fet-1"])
    )
    error_message = "The migration must leave develop unmanaged and plan a distinct Platform feature branch without replacing the old SDG addresses."
  }
}

run "platform_fet_bootstrap" {
  state_key = "platform-dev"
  command   = apply
  override_data {
    target = module.workspace["GLB FET PLATFORM AUTOMATION"].data.fabric_workspace.this
    values = {
      id          = "88888888-8888-4888-8888-888888888888"
      capacity_id = "77777777-7777-4777-8777-777777777777"
    }
  }
  assert {
    condition = (
      length(module.managed_deployment_pipeline) == 0 &&
      length(output.deployment_pipeline_ids) == 0
    )
    error_message = "Platform FET must not manage deployment pipelines."
  }
  assert {
    condition = (
      var.config_path == "./configs/platform-automation-processing/fet.yaml" &&
      var.environment == "" &&
      !fileexists("./config.yaml") &&
      local.environment == "FET" &&
      local.config == yamldecode(file("./configs/platform-automation-processing/fet.yaml"))
    )
    error_message = "Without env0 input variables, the default deployment must use the Platform FET entry point."
  }
  assert {
    condition = (
      length(output.workspace_ids) == 10 &&
      keys(output.lakehouse_ids) == ["lh_platform_processing"] &&
      keys(output.notebook_ids) == ["nb_platform_processing_ingest"] &&
      length(output.data_pipeline_ids) == 0 &&
      length(output.deployment_pipeline_ids) == 0 &&
      length(output.deployment_pipeline_stages) == 0 &&
      local.artifacts_by_name["lh_platform_processing"].workspace == "GLB FET PLATFORM AUTOMATION" &&
      local.artifacts_by_name["nb_platform_processing_ingest"].workspace == "GLB FET PLATFORM AUTOMATION PROCESSING" &&
      length(azuredevops_git_repository_file.notebook) == 0
    )
    error_message = "FET must deploy local artifacts without Fabric deployment pipelines or publishing notebook IDs to Git."
  }
  assert {
    condition = (
      keys(output.platform_additional_fabric_ids) == ["DEV", "INT", "PRD", "QUA"] &&
      alltrue([
        for items in values(output.platform_additional_fabric_ids) :
        keys(items.lakehouse_ids) == ["lh_platform_processing"] &&
        keys(items.environment_ids) == ["envrt_platform_processing_spark"] &&
        keys(items.notebook_ids) == ["nb_platform_processing_ingest"] &&
        length(items.data_pipeline_ids) == 0
      ])
    )
    error_message = "The FET entry point must additionally provision the Lakehouse, Spark Environment and notebook in DEV, INT, QUA and PRD."
  }
  assert {
    condition = (
      output.azdo_managed_by_this_state &&
      local.azdo.repository.name == "fabric-glb-platform-automation-processing" &&
      length(local.azdo_existing_branches) == 0 &&
      module.azdo["project"].managed_branch_names == toset(["feature/fet-1"]) &&
      !module.azdo["project"].branch_policies_managed &&
      length(output.azdo_pipeline_ids) == 3 &&
      alltrue([for status in values(module.azdo["project"].pipeline_queue_status) : status == "paused"])
    )
    error_message = "FET must leave develop unmanaged, create feature/fet-1 and three paused pipelines, and preserve existing develop policies and main."
  }
  assert {
    condition = (
      toset(keys(output.azdo_variable_group_ids)) == toset(["fabric-common-deployment", "fabric-glb-platform-automation-processing-deployment"]) &&
      !contains(module.azdo["project"].scaffold_paths, "README.md") &&
      alltrue([for path in module.azdo["project"].scaffold_paths : !startswith(path, "code/")]) &&
      !contains(keys(local.fabric_variables), "LakehousePipelineName") &&
      !contains(keys(local.fabric_variables), "fetDataPipelineId") &&
      !contains(keys(local.fabric_variables), "fetDeploymentPipelineId") &&
      !contains(keys(local.fabric_variables), "fetDeploymentPipelineName") &&
      !contains(keys(local.fabric_variables), "pipelineName") &&
      alltrue([for key in keys(local.fabric_variables) : !strcontains(lower(key), "deploymentpipeline") && !strcontains(key, "deployment_pipeline")]) &&
      !contains(keys(local.fabric_variables), "deployment_pipeline_pl_platform_processing_id") &&
      !contains(keys(local.fabric_variables), "deployment_pipeline_pl_platform_lakehouse_id") &&
      local.fabric_variables.fetLakehouseWorkspaceId == "88888888-8888-4888-8888-888888888888" &&
      local.fabric_variables.fetEnvironmentWorkspaceId == "11111111-1111-4111-8111-111111111111" &&
      local.fabric_variables.fetLakehouseWorkspaceName == "GLB FET PLATFORM AUTOMATION" &&
      !contains(keys(local.fabric_variables), "devLakehouseId") &&
      local.azdo.management.shared_variable_group_authorizations == false &&
      local.azdo.management.template_repository_authorizations == false &&
      local.azdo.management.environment_authorizations == false
    )
    error_message = "Use a new generated group, preserve README, reuse only the common group and leave shared permissions to DSI."
  }
  assert {
    condition = (
      length(try(local.artifacts_by_type["deployment_pipeline"], [])) == 0 &&
      !contains(keys(local.bindings), "deployment_pipeline") &&
      toset(keys(module.active_deployment_pipeline)) == toset(["pl_platform_lakehouse_v2", "pl_platform_processing_v2"]) &&
      length(module.managed_deployment_pipeline) == 0
    )
    error_message = "Platform must not declare deployment pipelines, while retaining v2 state-retirement addresses independently of YAML artifacts."
  }
  assert {
    condition = alltrue(flatten([
      for env, branch in { FET = "feature/fet-1", INT = "develop", DEV = "main", QUA = null, PRD = null } : [
        for suffix in ["", " PROCESSING"] :
        output.workspace_git_mapping["GLB ${env} PLATFORM AUTOMATION${suffix}"].branch == branch &&
        output.workspace_git_mapping["GLB ${env} PLATFORM AUTOMATION${suffix}"].repository == "fabric-glb-platform-automation-processing"
      ]
    ]))
    error_message = "Both workspace families must share the supplied repository and DSI Git branch mapping, with QUA/PRD unspecified."
  }
}

run "platform_optional_data_pipelines" {
  state_key = "platform-data-pipelines"
  command   = apply
  variables {
    config_path = "./tests/fixtures/platform-data-pipelines/dev.yaml"
  }
  assert {
    condition = (
      keys(output.data_pipeline_ids) == ["dp_processing"] &&
      keys(output.platform_additional_fabric_ids["FET"].data_pipeline_ids) == ["dp_lakehouse", "dp_processing"] &&
      length(output.deployment_pipeline_ids) == 0
    )
    error_message = "Optional Data Pipelines in both FET workspaces must be provisioned independently of the DEV pipeline with the same name."
  }
}

run "platform_dev" {
  state_key = "platform-dev-standalone"
  command   = apply
  variables {
    config_path = "./configs/platform-automation-processing/dev.yaml"
    environment = "DEV"
  }
  assert {
    condition = (
      keys(output.workspace_ids) == ["GLB DEV PLATFORM AUTOMATION", "GLB DEV PLATFORM AUTOMATION PROCESSING"] &&
      !output.azdo_managed_by_this_state &&
      length(output.azdo_pipeline_ids) == 0 &&
      length(output.azdo_variable_group_ids) == 0 &&
      length(azuredevops_git_repository_file.notebook) == 0 &&
      keys(output.lakehouse_ids) == ["lh_platform_processing"] &&
      keys(output.notebook_ids) == ["nb_platform_processing_ingest"] &&
      length(output.data_pipeline_ids) == 0 &&
      length(output.deployment_pipeline_ids) == 0 &&
      length(output.platform_additional_fabric_ids) == 0 &&
      local.artifacts_by_name["lh_platform_processing"].workspace == "GLB DEV PLATFORM AUTOMATION" &&
      local.artifacts_by_name["nb_platform_processing_ingest"].workspace == "GLB DEV PLATFORM AUTOMATION PROCESSING"
    )
    error_message = "DEV must define its Fabric artifacts without managing AZDO resources or notebook Git files."
  }
}

run "platform_int" {
  state_key = "platform-int"
  command   = apply
  variables {
    config_path = "./configs/platform-automation-processing/int.yaml"
    environment = "INT"
  }
  assert {
    condition = (
      keys(output.workspace_ids) == ["GLB INT PLATFORM AUTOMATION", "GLB INT PLATFORM AUTOMATION PROCESSING"] &&
      !output.azdo_managed_by_this_state &&
      length(output.azdo_pipeline_ids) == 0 &&
      length(output.azdo_variable_group_ids) == 0 &&
      length(azuredevops_git_repository_file.notebook) == 0 &&
      keys(output.lakehouse_ids) == ["lh_platform_processing"] &&
      keys(output.notebook_ids) == ["nb_platform_processing_ingest"] &&
      length(output.data_pipeline_ids) == 0 &&
      length(output.deployment_pipeline_ids) == 0 &&
      local.artifacts_by_name["lh_platform_processing"].workspace == "GLB INT PLATFORM AUTOMATION" &&
      local.artifacts_by_name["nb_platform_processing_ingest"].workspace == "GLB INT PLATFORM AUTOMATION PROCESSING"
    )
    error_message = "INT must provision its own Fabric artifacts without writing AZDO resources or notebook Git files."
  }
}

run "platform_qua" {
  state_key = "platform-qua"
  command   = apply
  variables {
    config_path = "./configs/platform-automation-processing/qua.yaml"
    environment = "QUA"
  }
  assert {
    condition = (
      keys(output.workspace_ids) == ["GLB QUA PLATFORM AUTOMATION", "GLB QUA PLATFORM AUTOMATION PROCESSING"] &&
      !output.azdo_managed_by_this_state &&
      length(output.azdo_pipeline_ids) == 0 &&
      length(output.azdo_variable_group_ids) == 0 &&
      length(azuredevops_git_repository_file.notebook) == 0 &&
      keys(output.lakehouse_ids) == ["lh_platform_processing"] &&
      keys(output.notebook_ids) == ["nb_platform_processing_ingest"] &&
      length(output.data_pipeline_ids) == 0 &&
      length(output.deployment_pipeline_ids) == 0 &&
      local.artifacts_by_name["lh_platform_processing"].workspace == "GLB QUA PLATFORM AUTOMATION" &&
      local.artifacts_by_name["nb_platform_processing_ingest"].workspace == "GLB QUA PLATFORM AUTOMATION PROCESSING"
    )
    error_message = "QUA must provision its own Fabric artifacts without writing AZDO resources or notebook Git files."
  }
}

run "platform_prd" {
  state_key = "platform-prd"
  command   = apply
  variables {
    config_path = "./configs/platform-automation-processing/prd.yaml"
    environment = "PRD"
  }
  assert {
    condition = (
      keys(output.workspace_ids) == ["GLB PRD PLATFORM AUTOMATION", "GLB PRD PLATFORM AUTOMATION PROCESSING"] &&
      !output.azdo_managed_by_this_state &&
      length(output.azdo_pipeline_ids) == 0 &&
      length(output.azdo_variable_group_ids) == 0 &&
      length(azuredevops_git_repository_file.notebook) == 0 &&
      keys(output.lakehouse_ids) == ["lh_platform_processing"] &&
      keys(output.notebook_ids) == ["nb_platform_processing_ingest"] &&
      length(output.data_pipeline_ids) == 0 &&
      length(output.deployment_pipeline_ids) == 0 &&
      local.artifacts_by_name["lh_platform_processing"].workspace == "GLB PRD PLATFORM AUTOMATION" &&
      local.artifacts_by_name["nb_platform_processing_ingest"].workspace == "GLB PRD PLATFORM AUTOMATION PROCESSING"
    )
    error_message = "PRD must provision its own Fabric artifacts without writing AZDO resources or notebook Git files."
  }
}

run "platform_reject_wrong_environment" {
  state_key = "platform-wrong-environment"
  command   = plan
  variables {
    config_path = "./configs/platform-automation-processing/fet.yaml"
    environment = "DEV"
  }
  expect_failures = [terraform_data.contract]
}

run "platform_fet_repeat_plan" {
  state_key = "platform-dev"
  command   = plan
  override_data {
    target = module.workspace["GLB FET PLATFORM AUTOMATION"].data.fabric_workspace.this
    values = {
      id          = "88888888-8888-4888-8888-888888888888"
      capacity_id = "77777777-7777-4777-8777-777777777777"
    }
  }
  variables {
    config_path = "./configs/platform-automation-processing/fet.yaml"
    environment = "FET"
  }
  assert {
    condition = (
      length(output.azdo_pipeline_ids) == 3 && length(output.azdo_variable_group_ids) == 2 &&
      output.lakehouse_ids == run.platform_fet_bootstrap.lakehouse_ids &&
      output.environment_ids == run.platform_fet_bootstrap.environment_ids &&
      output.notebook_ids == run.platform_fet_bootstrap.notebook_ids &&
      output.platform_additional_fabric_ids == run.platform_fet_bootstrap.platform_additional_fabric_ids
    )
    error_message = "A repeated Platform plan must preserve Fabric artifact IDs across all five environments and retain FET Azure DevOps resources."
  }
}
