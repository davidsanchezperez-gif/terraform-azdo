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

run "creation_test_rejects_workspace_assignment" {
  state_key = "invalid-pipeline-creation-test"
  command   = plan
  variables {
    config_path = "./tests/fixtures/pipeline-test-with-workspace.yaml"
  }
  expect_failures = [fabric_deployment_pipeline.creation_test["processing"]]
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
  override_resource {
    target = module.azdo["project"].azuredevops_git_repository_branch.project["develop"]
    values = { id = "33333333-3333-4333-8333-333333333333:develop" }
  }
}

run "retire_all_pipelines_and_deploy_remaining_resources" {
  state_key = "pipeline-retirement"
  command   = apply
  override_resource {
    target = module.azdo["project"].azuredevops_git_repository_branch.project["develop"]
    values = { id = "33333333-3333-4333-8333-333333333333:develop" }
  }
  assert {
    condition = (
      toset(keys(module.deployment_pipeline)) == toset(["pl_platform_lakehouse", "pl_platform_processing"]) &&
      toset(keys(module.active_deployment_pipeline)) == toset(["pl_platform_lakehouse_v2", "pl_platform_processing_v2"]) &&
      length(output.deployment_pipeline_ids) == 0 &&
      length(output.deployment_pipeline_stages) == 0 &&
      length(output.lakehouse_ids) == 1 &&
      length(output.notebook_ids) == 1 &&
      output.deployment_pipeline_creation_test["processing"].id == run.legacy_pipeline_state.creation_test_id &&
      fabric_deployment_pipeline_role_assignment.creation_test_admin["User:d8bd2c0a-6023-4000-a0e9-7a1914bafc49"].id == run.legacy_pipeline_state.creation_test_admin_id &&
      alltrue([for grant in values(fabric_deployment_pipeline_role_assignment.creation_test_admin) : grant.deployment_pipeline_id == run.legacy_pipeline_state.creation_test_id]) &&
      length(output.azdo_pipeline_ids) == 3 &&
      length(output.azdo_variable_group_ids) == 2
    )
    error_message = "Retirement must preserve old pipelines, the existing diagnostic pipeline and its first Admin grant while adding the second user."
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
  override_resource {
    target = module.azdo["project"].azuredevops_git_repository_branch.project["develop"]
    values = { id = "33333333-3333-4333-8333-333333333333:develop" }
  }
  assert {
    condition = (
      data.azuredevops_git_repository.branch_repository["project"].id == "33333333-3333-4333-8333-333333333333" &&
      local.azdo_existing_branches == toset(["develop"]) &&
      module.azdo["project"].managed_branch_names == toset(["feature/fet-1", "develop"])
    )
    error_message = "The migration must plan successfully from protected SDG branches to distinct Platform branches without replacing the SDG addresses."
  }
}

run "platform_dev_bootstrap" {
  state_key = "platform-dev"
  command   = apply
  override_resource {
    target = module.azdo["project"].azuredevops_git_repository_branch.project["develop"]
    values = { id = "33333333-3333-4333-8333-333333333333:develop" }
  }
  override_data {
    target = module.workspace["GLB DEV PLATFORM AUTOMATION"].data.fabric_workspace.this
    values = {
      id          = "88888888-8888-4888-8888-888888888888"
      capacity_id = "77777777-7777-4777-8777-777777777777"
    }
  }
  assert {
    condition = (
      keys(output.deployment_pipeline_creation_test) == ["processing"] &&
      output.deployment_pipeline_creation_test["processing"].name == "pl_platform_processing_empty_test" &&
      [for stage in output.deployment_pipeline_creation_test["processing"].stages : stage.display_name] == ["DEV", "QUA"] &&
      alltrue([for stage in output.deployment_pipeline_creation_test["processing"].stages : stage.workspace_id == null && !stage.is_public]) &&
      length(module.managed_deployment_pipeline) == 0 &&
      toset(keys(fabric_deployment_pipeline_role_assignment.creation_test_admin)) == toset([
        "User:d8bd2c0a-6023-4000-a0e9-7a1914bafc49",
        "User:16c3c641-ec5e-4723-9110-0cac26be3419",
      ]) &&
      alltrue([
        for grant in values(fabric_deployment_pipeline_role_assignment.creation_test_admin) :
        grant.deployment_pipeline_id == output.deployment_pipeline_creation_test["processing"].id &&
        grant.principal.type == "User" && grant.role == "Admin"
      ])
    )
    error_message = "The isolated test must keep two empty stages and grant both confirmed users pipeline Admin, with production pipelines disabled."
  }
  assert {
    condition = (
      var.config_path == "./configs/platform-automation-processing/dev.yaml" &&
      var.environment == "" &&
      !fileexists("./config.yaml") &&
      local.config == yamldecode(file("./configs/platform-automation-processing/dev.yaml"))
    )
    error_message = "Without env0 input variables, the default deployment must load only Platform DEV from configs/."
  }
  assert {
    condition = (
      length(output.workspace_ids) == 10 &&
      keys(output.lakehouse_ids) == ["lh_platform_processing"] &&
      keys(output.notebook_ids) == ["nb_platform_processing_ingest"] &&
      length(output.data_pipeline_ids) == 0 &&
      length(output.deployment_pipeline_ids) == 0 &&
      length(output.deployment_pipeline_stages) == 0 &&
      local.artifacts_by_name["lh_platform_processing"].workspace == "GLB DEV PLATFORM AUTOMATION" &&
      local.artifacts_by_name["nb_platform_processing_ingest"].workspace == "GLB DEV PLATFORM AUTOMATION PROCESSING" &&
      length(azuredevops_git_repository_file.notebook) == 0
    )
    error_message = "DEV must deploy local artifacts without Fabric deployment pipelines or publishing DEV IDs to FET Git."
  }
  assert {
    condition = (
      output.azdo_managed_by_this_state &&
      local.azdo.repository.name == "fabric-glb-platform-automation-processing" &&
      local.azdo_existing_branches == toset(["develop"]) &&
      module.azdo["project"].managed_branch_names == toset(["feature/fet-1", "develop"]) &&
      !module.azdo["project"].branch_policies_managed &&
      length(output.azdo_pipeline_ids) == 3 &&
      alltrue([for status in values(module.azdo["project"].pipeline_queue_status) : status == "paused"])
    )
    error_message = "DEV must import existing develop, create feature/fet-1 and three paused pipelines, and preserve existing develop policies and main."
  }
  assert {
    condition = (
      toset(keys(output.azdo_variable_group_ids)) == toset(["fabric-common-deployment", "fabric-glb-platform-automation-processing-deployment"]) &&
      !contains(module.azdo["project"].scaffold_paths, "README.md") &&
      alltrue([for path in module.azdo["project"].scaffold_paths : !startswith(path, "code/")]) &&
      !contains(keys(local.fabric_variables), "LakehousePipelineName") &&
      !contains(keys(local.fabric_variables), "devDataPipelineId") &&
      !contains(keys(local.fabric_variables), "devDeploymentPipelineId") &&
      !contains(keys(local.fabric_variables), "devDeploymentPipelineName") &&
      !contains(keys(local.fabric_variables), "pipelineName") &&
      alltrue([for key in keys(local.fabric_variables) : !strcontains(lower(key), "deploymentpipeline") && !strcontains(key, "deployment_pipeline")]) &&
      !contains(keys(local.fabric_variables), "deployment_pipeline_pl_platform_processing_id") &&
      !contains(keys(local.fabric_variables), "deployment_pipeline_pl_platform_lakehouse_id") &&
      local.fabric_variables.devLakehouseWorkspaceId == "88888888-8888-4888-8888-888888888888" &&
      local.fabric_variables.devEnvironmentWorkspaceId == "11111111-1111-4111-8111-111111111111" &&
      local.fabric_variables.devLakehouseWorkspaceName == "GLB DEV PLATFORM AUTOMATION" &&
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
    error_message = "Platform must declare only the isolated test, while retaining v2 state-retirement addresses independently of YAML artifacts."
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

run "fabric_dev_workspace_probe_plan" {
  state_key = "platform-dev"
  command   = plan
  variables {
    environment                = "DEV"
    fabric_dev_workspace_probe = true
  }
  assert {
    condition = (
      terraform_data.fabric_dev_workspace_probe[0].input.pipeline_id == run.platform_dev_bootstrap.deployment_pipeline_creation_test["processing"].id &&
      terraform_data.fabric_dev_workspace_probe[0].input.workspace_id == run.platform_dev_bootstrap.workspace_ids["GLB DEV PLATFORM AUTOMATION PROCESSING"]
    )
    error_message = "The opt-in probe must target the existing diagnostic pipeline and the DEV Processing workspace."
  }
}

run "fabric_dev_workspace_probe_rejects_non_dev" {
  command = plan
  variables {
    config_path                = "./configs/platform-automation-processing/qua.yaml"
    environment                = "QUA"
    fabric_dev_workspace_probe = true
  }
  expect_failures = [var.fabric_dev_workspace_probe]
}

run "platform_fet" {
  state_key = "platform-fet"
  command   = apply
  variables {
    config_path = "./configs/platform-automation-processing/fet.yaml"
    environment = "FET"
  }
  assert {
    condition = (
      keys(output.workspace_ids) == ["GLB FET PLATFORM AUTOMATION", "GLB FET PLATFORM AUTOMATION PROCESSING"] &&
      !output.azdo_managed_by_this_state &&
      length(output.azdo_pipeline_ids) == 0 &&
      length(output.azdo_variable_group_ids) == 0 &&
      length(azuredevops_git_repository_file.notebook) == 0 &&
      keys(output.lakehouse_ids) == ["lh_platform_processing"] &&
      keys(output.notebook_ids) == ["nb_platform_processing_ingest"] &&
      length(output.data_pipeline_ids) == 0 &&
      length(output.deployment_pipeline_ids) == 0 &&
      length(output.deployment_pipeline_creation_test) == 0 &&
      length(fabric_deployment_pipeline_role_assignment.creation_test_admin) == 0 &&
      local.artifacts_by_name["lh_platform_processing"].workspace == "GLB FET PLATFORM AUTOMATION" &&
      local.artifacts_by_name["nb_platform_processing_ingest"].workspace == "GLB FET PLATFORM AUTOMATION PROCESSING"
    )
    error_message = "FET must provision its own Fabric artifacts without writing AZDO resources or notebook Git files."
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

run "platform_dev_repeat_plan" {
  state_key = "platform-dev"
  command   = plan
  override_resource {
    target = module.azdo["project"].azuredevops_git_repository_branch.project["develop"]
    values = { id = "33333333-3333-4333-8333-333333333333:develop" }
  }
  override_data {
    target = module.workspace["GLB DEV PLATFORM AUTOMATION"].data.fabric_workspace.this
    values = {
      id          = "88888888-8888-4888-8888-888888888888"
      capacity_id = "77777777-7777-4777-8777-777777777777"
    }
  }
  variables {
    config_path = "./configs/platform-automation-processing/dev.yaml"
    environment = "DEV"
  }
  assert {
    condition     = length(output.azdo_pipeline_ids) == 3 && length(output.azdo_variable_group_ids) == 2
    error_message = "A repeated DEV plan must retain the new project's pipeline and group identities."
  }
}
