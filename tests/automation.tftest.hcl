mock_provider "fabric" {
  mock_data "fabric_workspace" {
    defaults = {
      id           = "11111111-1111-4111-8111-111111111111"
      display_name = "DDA DEV Fabric Automation SDG"
      capacity_id  = "77777777-7777-4777-8777-777777777777"
    }
  }
  mock_resource "fabric_environment" {
    defaults = {
      id = "22222222-2222-4222-8222-222222222222"
    }
  }
  mock_resource "fabric_deployment_pipeline" {
    defaults = {
      id = "66666666-6666-4666-8666-666666666666"
    }
  }
}

mock_provider "azuredevops" {
  mock_data "azuredevops_git_repository" {
    defaults = {
      id = "33333333-3333-4333-8333-333333333333"
    }
  }
  mock_data "azuredevops_environment" {
    defaults = {
      id = "100"
    }
  }
  mock_data "azuredevops_variable_group" {
    defaults = {
      id = "200"
    }
  }
  mock_data "azuredevops_build_definition" {
    defaults = {
      id           = "300"
      queue_status = "paused"
    }
  }
  mock_resource "azuredevops_build_definition" {
    defaults = {
      id = "300"
    }
  }
}

variables {
  config_path = "./configs/data-points-model/dev.yaml"
}

run "integrated_dev" {
  state_key = "integrated-dev"
  command   = apply
  override_resource {
    target = module.azdo["project"].azuredevops_git_repository_branch.project["feature/fet-1"]
    values = { id = "33333333-3333-4333-8333-333333333333:feature/fet-1" }
  }
  override_resource {
    target = module.azdo["project"].azuredevops_git_repository_branch.project["develop"]
    values = { id = "33333333-3333-4333-8333-333333333333:develop" }
  }
  variables {
    environment = "DEV"
  }

  assert {
    condition = (
      var.config_path == "./configs/data-points-model/dev.yaml" &&
      !fileexists("./config.yaml") &&
      local.config == yamldecode(file("./configs/data-points-model/dev.yaml"))
    )
    error_message = "The explicit SDG deployment must load its single canonical config under configs/, without a root config.yaml."
  }
  assert {
    condition = (
      !module.azdo["project"].branch_policies_managed &&
      !contains(module.azdo["project"].scaffold_paths, "README.md")
    )
    error_message = "Existing develop policies and the existing implementation README must remain unmanaged."
  }
  assert {
    condition     = output.azdo_managed_by_this_state && length(output.azdo_pipeline_ids) == 3
    error_message = "DEV must own the build, PR quality and release pipeline definitions."
  }
  assert {
    condition = (
      module.azdo["project"].managed_branch_names == toset(["feature/fet-1", "develop"]) &&
      local.azdo_existing_branches == toset(["feature/fet-1", "develop"])
    )
    error_message = "DEV must declare both existing branches for import and exclude the DSI-owned default branch."
  }
  assert {
    condition     = alltrue([for status in values(module.azdo["project"].pipeline_queue_status) : status == "paused"])
    error_message = "Pipelines must remain paused until DSI completes the bootstrap review."
  }
  assert {
    condition     = contains(module.azdo["project"].scaffold_paths, "devops/azdo-fabric-main-build.yml") && !contains(module.azdo["project"].scaffold_paths, "devops/azdo-fabric-main-build.yml.tftpl")
    error_message = "Terraform templates must be rendered and committed without the .tftpl suffix."
  }
  assert {
    condition     = contains(module.azdo["project"].scaffold_paths, "code/notebooks/nb_data_points_ingest.py")
    error_message = "The initial commit must include the same notebook source used for Fabric provisioning."
  }
  assert {
    condition = (
      length(output.lakehouse_ids) == 2 &&
      length(output.notebook_ids) == 2 &&
      length(output.azdo_variable_group_ids) == 3
    )
    error_message = "Existing Fabric artifacts and managed/referenced variable groups must be retained."
  }
  assert {
    condition = (
      contains(keys(output.azdo_variable_group_ids), "fabric-common-glb-automation-sdg-deployment_2") &&
      !contains(keys(output.azdo_variable_group_ids), "fabric-common-glb-automation-sdg-deployment") &&
      local.azdo.variable_groups["fabric-common-glb-automation-sdg-deployment_2"].variables.environment == "DEV" &&
      local.azdo.variable_groups["fabric-common-glb-automation-sdg-deployment_2"].variables.hello == "world"
    )
    error_message = "The replacement test group must be managed with baseline test variables, without reading the inaccessible original."
  }
  assert {
    condition = (
      strcontains(azuredevops_git_repository_file.notebook["fabric/nb_data_points_ingest.Notebook/notebook-content.py"].content, output.environment_ids["envrt_data_points_spark"]) &&
      !strcontains(azuredevops_git_repository_file.notebook["fabric/nb_data_points_ingest.Notebook/notebook-content.py"].content, "{{ .EnvironmentID }}")
    )
    error_message = "Git notebook definitions must contain actual Fabric environment IDs, not unresolved tokens."
  }
  assert {
    condition = (
      local.fabric_variables.devWorkspaceId == output.workspace_id &&
      local.fabric_variables.devLakehouseId == output.lakehouse_ids["lh_data_points_model"] &&
      local.fabric_variables.environmentName == "envrt_data_points_spark"
    )
    error_message = "Template-compatible variables must come from the selected Fabric artifacts."
  }
  assert {
    condition = (
      local.fabric_variables.devlakehouseName == "lh_data_points_model" &&
      local.fabric_variables.LakehousePipelineName == "dp_data_points_ingest" &&
      local.fabric_variables.devLakehousePipelineId == output.data_pipeline_ids["dp_data_points_ingest"] &&
      local.fabric_variables.devDeploymentPipelineId == output.deployment_pipeline_ids["pl_data_points_model"] &&
      local.fabric_variables.devEnvironmentId == output.environment_ids["envrt_data_points_spark"] &&
      local.fabric_variables.pipelineName == "pl_data_points_model"
    )
    error_message = "Screenshot aliases must use the selected primary data pipeline without changing the legacy deployment pipeline alias."
  }
  assert {
    condition = (
      local.fabric_variables.devLakehouse_lh_data_points_model_2Id == output.lakehouse_ids["lh_data_points_model_2"] &&
      local.fabric_variables.devDataPipeline_dp_data_points_ingest_2Id == output.data_pipeline_ids["dp_data_points_ingest_2"] &&
      local.fabric_variables.devNotebook_nb_data_points_ingest_2EnvironmentId == output.environment_ids["envrt_data_points_spark"] &&
      local.fabric_variables.deployment_pipeline_pl_data_points_model_id == output.deployment_pipeline_ids["pl_data_points_model"] &&
      local.fabric_variables.workspace_DDA_DEV_Fabric_Automation_SDG_capacity_id == "77777777-7777-4777-8777-777777777777"
    )
    error_message = "Every secondary artifact, its workspace/environment and the available capacity must be exported."
  }
  assert {
    condition = (
      local.fabric_variables.devDeploymentPipeline_pl_data_points_modelStage1Id == output.deployment_pipeline_stages["pl_data_points_model"][0].id &&
      local.fabric_variables.devDeploymentPipeline_pl_data_points_modelStage1WorkspaceId == output.workspace_id &&
      local.fabric_variables.devDeploymentPipeline_pl_data_points_modelStage2Name == "Test" &&
      !contains(keys(local.fabric_variables), "devDeploymentPipeline_pl_data_points_modelStage2WorkspaceId")
    )
    error_message = "Export deployment stage IDs and names, but never invent a workspace for an unassigned stage."
  }
  assert {
    condition = (
      length(local.fabric_variables) == 139 &&
      length(distinct([for name in keys(local.fabric_variables) : lower(name)])) == length(local.fabric_variables) &&
      alltrue([for value in values(local.fabric_variables) : value != null]) &&
      !contains(keys(local.fabric_variables), "fetLakehouseId") &&
      !contains(keys(local.fabric_variables), "quaLakehouseId") &&
      !contains(keys(local.fabric_variables), "prdLakehouseId") &&
      local.fabric_variables.azdoProjectId == local.azdo.project_id &&
      local.fabric_variables.azdoRepositoryId == output.azdo_repository_id
    )
    error_message = "The sample with an assigned capacity must export exactly 139 non-null, case-insensitively unique variables without fabricating values for other states."
  }
  assert {
    condition = yamldecode(templatefile("./implementation_repositories/devops/azdo-fabric-main-build.yml.tftpl", merge(local.azdo.scaffold_parameters, {
      default_branch = local.azdo.repository.default_branch
      policy_branch  = local.azdo.branch_policy.branch
    }))).stages[0].parameters.run_publish_environment == false
    error_message = "Wheel/environment publication must remain disabled."
  }
  assert {
    condition = yamldecode(templatefile("./implementation_repositories/devops/azdo-fabric-main-release.yml.tftpl", merge(local.azdo.scaffold_parameters, {
      default_branch = local.azdo.repository.default_branch
      policy_branch  = local.azdo.branch_policy.branch
    }))).resources.pipelines[0].source == "fabric-glb-automation-sdg-main-build"
    error_message = "The release pipeline must consume the configured build pipeline."
  }
  assert {
    condition = yamldecode(templatefile("./implementation_repositories/devops/azdo-fabric-main-build-pr.yml.tftpl", merge(local.azdo.scaffold_parameters, {
      default_branch = local.azdo.repository.default_branch
      policy_branch  = local.azdo.branch_policy.branch
    }))).pr == "none"
    error_message = "Azure Repos PR validation must use branch policy, not a YAML PR trigger."
  }
  assert {
    condition     = jsondecode(file("./config.schema.json")).definitions.azureDevOps.properties.project_id.format == "uuid" && can(regex("^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$", local.azdo.project_id))
    error_message = "The JSON schema must parse and declare the AZDO project GUID contract."
  }
}

run "other_environment_does_not_own_azdo" {
  state_key = "other-environment"
  command   = plan
  variables {
    environment = "QUA"
  }
  assert {
    condition     = !output.azdo_managed_by_this_state && length(output.azdo_pipeline_ids) == 0 && length(output.azdo_variable_group_ids) == 0
    error_message = "A non-management environment must not create duplicate AZDO resources."
  }
  assert {
    condition = (
      contains(keys(local.template_variables), "quaLakehouseId") &&
      !contains(keys(local.template_variables), "devLakehouseId") &&
      length(local.azdo_variables) == 0
    )
    error_message = "Non-owner states may expose their own prefixed outputs but must not publish AZDO groups or export another environment's aliases."
  }
}

run "empty_environment_preserves_dev_default" {
  state_key = "empty-environment"
  command   = plan
  override_resource {
    target = module.azdo["project"].azuredevops_git_repository_branch.project["feature/fet-1"]
    values = { id = "33333333-3333-4333-8333-333333333333:feature/fet-1" }
  }
  override_resource {
    target = module.azdo["project"].azuredevops_git_repository_branch.project["develop"]
    values = { id = "33333333-3333-4333-8333-333333333333:develop" }
  }
  variables {
    environment = ""
  }
  assert {
    condition     = output.azdo_managed_by_this_state && output.naming_prefix == "ENRDEVDATAPOINTSMODEL"
    error_message = "The existing empty-environment DEV behavior must be preserved."
  }
}

run "fabric_only_backward_compatibility" {
  state_key = "fabric-only"
  command   = apply
  variables {
    environment = "DEV"
    config_path = "./tests/fixtures/fabric-only.yaml"
  }
  assert {
    condition     = !output.azdo_managed_by_this_state && length(output.notebook_ids) == 1 && length(output.lakehouse_ids) == 1
    error_message = "A legacy config without azure_devops must remain Fabric-only."
  }
  assert {
    condition     = contains(keys(local.fabric_variables), "notebook_nb_legacy_id") && !contains(keys(local.fabric_variables), "notebook_nb-legacy_id")
    error_message = "Artifact names must be normalized to valid AZDO variable names without changing the Fabric artifact names."
  }
}

run "reject_unknown_dependency" {
  state_key = "unknown-dependency"
  command   = plan
  variables {
    config_path = "./tests/fixtures/invalid-dependency.yaml"
  }
  expect_failures = [terraform_data.contract]
}

run "key_vault_variable_groups" {
  state_key = "key-vault"
  command   = apply
  module {
    source = "./modules/azdo_variable_groups"
  }
  variables {
    project_id        = "44444444-4444-4444-8444-444444444444"
    referenced_groups = ["project-secrets"]
    pipeline_ids      = { release = 123 }
    groups = {
      project-secrets = {
        key_vault = {
          name                = "example-vault"
          service_endpoint_id = "55555555-5555-4555-8555-555555555555"
          secret_names        = ["client-id"]
        }
      }
    }
  }
  assert {
    condition     = azuredevops_variable_group.this["project-secrets"].allow_access == false && azuredevops_variable_group.this["project-secrets"].key_vault[0].name == "example-vault"
    error_message = "Key Vault groups must remain pipeline-scoped and link secret names to the existing service connection."
  }
  assert {
    condition     = azuredevops_pipeline_authorization.managed["project-secrets/release"].pipeline_id == 123
    error_message = "Managed variable groups must be authorized for the explicit pipeline only."
  }
}

run "reject_mixed_key_vault_group" {
  state_key = "mixed-key-vault"
  command   = plan
  module {
    source = "./modules/azdo_variable_groups"
  }
  variables {
    project_id        = "44444444-4444-4444-8444-444444444444"
    referenced_groups = []
    pipeline_ids      = {}
    groups = {
      invalid = {
        variables = { environment = "DEV" }
        key_vault = {
          name                = "example-vault"
          service_endpoint_id = "55555555-5555-4555-8555-555555555555"
          secret_names        = ["client-id"]
        }
      }
    }
  }
  expect_failures = [var.groups]
}

run "required_reviewers_and_endpoint_authorization" {
  state_key = "required-reviewers"
  command   = apply
  module {
    source = "./modules/azdo"
  }
  variables {
    config = merge(yamldecode(file("./configs/data-points-model/dev.yaml")).azure_devops, {
      management = {
        branch_policies    = true
        branch_permissions = true
      }
      repository = merge(yamldecode(file("./configs/data-points-model/dev.yaml")).azure_devops.repository, {
        default_branch    = "trunk"
        existing_branches = []
      })
      branch_policy = merge(yamldecode(file("./configs/data-points-model/dev.yaml")).azure_devops.branch_policy, {
        branch                        = "review"
        required_reviewer_ids         = ["77777777-7777-4777-8777-777777777777"]
        contributors_group_descriptor = "vssgp.test-group"
      })
      additional_authorizations = {
        sonar = {
          resource_id = "55555555-5555-4555-8555-555555555555"
          type        = "endpoint"
          pipelines   = ["fabric-glb-automation-sdg-pr-code-review"]
        }
      }
    })
  }
  assert {
    condition     = length(azuredevops_branch_policy_auto_reviewers.managed) == 1 && azuredevops_branch_policy_min_reviewers.managed[0].settings[0].submitter_can_vote == false
    error_message = "Configured owner approval must be mandatory and self-approval disabled."
  }
  assert {
    condition     = !contains(keys(azuredevops_git_permissions.managed[0].permissions), "GenericContribute") && azuredevops_git_permissions.managed[0].permissions.PolicyExempt == "Deny"
    error_message = "Protect direct pushes without denying contributors the ability to complete reviewed PRs."
  }
  assert {
    condition     = length(azuredevops_pipeline_authorization.additional) == 1 && azuredevops_pipeline_authorization.additional["sonar/fabric-glb-automation-sdg-pr-code-review"].pipeline_id == 300
    error_message = "Existing service connections must be authorized only for explicitly selected pipelines."
  }
  assert {
    condition = (
      yamldecode(azuredevops_git_repository_file.scaffold["devops/azdo-fabric-main-build.yml"].content).trigger.branches.include[0] == "trunk" &&
      yamldecode(azuredevops_git_repository_file.scaffold["devops/azdo-fabric-main-build.yml"].content).trigger.branches.include[1] == "review" &&
      yamldecode(azuredevops_git_repository_file.scaffold["devops/azdo-fabric-main-release.yml"].content).resources.pipelines[0].trigger.branches.include[0] == "trunk"
    )
    error_message = "Build/release triggers must follow the configured branches rather than hard-coded main/develop."
  }
}

run "reject_cyclic_dependency" {
  state_key = "cyclic-dependency"
  command   = plan
  variables {
    config_path = "./tests/fixtures/cyclic-dependency.yaml"
  }
  expect_failures = [terraform_data.contract]
}

run "template_wins_over_plain_twin" {
  state_key = "template-twin"
  command   = apply
  module {
    source = "./modules/azdo"
  }
  variables {
    config = merge(yamldecode(file("./configs/data-points-model/dev.yaml")).azure_devops, {
      management = { branch_policies = true }
      repository = merge(yamldecode(file("./configs/data-points-model/dev.yaml")).azure_devops.repository, {
        existing_branches = []
        scaffold = {
          branch     = "feature/scaffold-test"
          source_dir = "tests/fixtures/scaffold"
        }
      })
      pipelines = { test-build = { yaml_path = "devops/test.yml" } }
      scaffold_parameters = merge(yamldecode(file("./configs/data-points-model/dev.yaml")).azure_devops.scaffold_parameters, {
        build_pipeline_name = "test-build"
      })
      branch_policy = merge(yamldecode(file("./configs/data-points-model/dev.yaml")).azure_devops.branch_policy, {
        build_validation_pipeline = "test-build"
      })
    })
  }
  assert {
    condition     = yamldecode(azuredevops_git_repository_file.scaffold["devops/test.yml"].content).name == "rendered"
    error_message = "When a plain scaffold file and a .tftpl twin coexist, the template must win."
  }
  assert {
    condition = (
      output.scaffold_branch == "refs/heads/feature/scaffold-test" &&
      azuredevops_git_repository_file.scaffold["devops/test.yml"].branch == output.scaffold_branch &&
      azuredevops_branch_policy_min_reviewers.managed[0].settings[0].scope[0].repository_ref == "refs/heads/develop"
    )
    error_message = "Files and policies must target the configured native branch resources."
  }
}

run "native_branches_with_distinct_pipeline_source" {
  state_key = "distinct-pipeline-source"
  command   = plan
  module {
    source = "./modules/azdo"
  }
  variables {
    config = merge(yamldecode(file("./configs/data-points-model/dev.yaml")).azure_devops, {
      repository = merge(yamldecode(file("./configs/data-points-model/dev.yaml")).azure_devops.repository, {
        existing_branches = []
        scaffold = merge(yamldecode(file("./configs/data-points-model/dev.yaml")).azure_devops.repository.scaffold, {
          pipelines_branch = "release"
        })
      })
    })
  }
  assert {
    condition = (
      output.managed_branch_names == toset(["feature/fet-1", "develop", "release"]) &&
      alltrue([for branch in values(azuredevops_git_repository_branch.project) : branch.ref_branch == "refs/heads/main"])
    )
    error_message = "Missing scaffold, policy and distinct pipeline-source branches must be declared once, created from main."
  }
}

run "native_branches_exclude_default_policy_and_pipeline_source" {
  state_key = "default-policy"
  command   = plan
  module {
    source = "./modules/azdo"
  }
  variables {
    config = merge(yamldecode(file("./configs/data-points-model/dev.yaml")).azure_devops, {
      repository = merge(yamldecode(file("./configs/data-points-model/dev.yaml")).azure_devops.repository, {
        existing_branches = []
        scaffold = merge(yamldecode(file("./configs/data-points-model/dev.yaml")).azure_devops.repository.scaffold, {
          pipelines_branch = "main"
        })
      })
      branch_policy = merge(yamldecode(file("./configs/data-points-model/dev.yaml")).azure_devops.branch_policy, {
        branch = "main"
      })
    })
  }
  assert {
    condition     = output.managed_branch_names == toset(["feature/fet-1"])
    error_message = "The existing DSI-owned default branch must never become a managed branch."
  }
}

run "reject_import_of_unmanaged_branch" {
  state_key = "invalid-import"
  command   = plan
  module {
    source = "./modules/azdo"
  }
  variables {
    config = merge(yamldecode(file("./configs/data-points-model/dev.yaml")).azure_devops, {
      repository = merge(yamldecode(file("./configs/data-points-model/dev.yaml")).azure_devops.repository, {
        existing_branches = ["main", "unmanaged"]
      })
    })
  }
  expect_failures = [var.config]
}

run "preserve_unmanaged_branch_and_policies" {
  state_key = "preserve-unmanaged-branch"
  command   = plan
  module {
    source = "./modules/azdo"
  }
  variables {
    config = merge(yamldecode(file("./configs/platform-automation-processing/fet.yaml")).azure_devops, {
      management = merge(yamldecode(file("./configs/platform-automation-processing/fet.yaml")).azure_devops.management, {
        branch_permissions = true
      })
      branch_policy = merge(yamldecode(file("./configs/platform-automation-processing/fet.yaml")).azure_devops.branch_policy, {
        branch                        = "Develop"
        contributors_group_descriptor = "vssgp.test-group"
      })
    })
  }
  assert {
    condition = (
      output.managed_branch_names == toset(["feature/fet-1"]) &&
      !output.branch_policies_managed &&
      length(azuredevops_git_permissions.managed) == 0 &&
      alltrue([for f in values(azuredevops_git_repository_file.scaffold) : f.branch == "refs/heads/feature/fet-1"])
    )
    error_message = "Unmanaged develop must have no managed branch, policy, permissions or scaffold writes."
  }
}

run "reject_unmanaged_scaffold_branch" {
  state_key = "invalid-unmanaged-scaffold"
  command   = plan
  module {
    source = "./modules/azdo"
  }
  variables {
    config = merge(yamldecode(file("./configs/platform-automation-processing/fet.yaml")).azure_devops, {
      repository = merge(yamldecode(file("./configs/platform-automation-processing/fet.yaml")).azure_devops.repository, {
        unmanaged_branches = ["FEATURE/FET-1"]
      })
    })
  }
  expect_failures = [var.config]
}

run "reject_import_of_externally_owned_branch" {
  state_key = "invalid-unmanaged-import"
  command   = plan
  module {
    source = "./modules/azdo"
  }
  variables {
    config = merge(yamldecode(file("./configs/platform-automation-processing/fet.yaml")).azure_devops, {
      repository = merge(yamldecode(file("./configs/platform-automation-processing/fet.yaml")).azure_devops.repository, {
        existing_branches  = ["develop"]
        unmanaged_branches = ["Develop"]
      })
    })
  }
  expect_failures = [var.config]
}

run "preserve_all_existing_branch_policies_and_permissions" {
  state_key = "preserve-existing-policies"
  command   = plan
  module {
    source = "./modules/azdo"
  }
  variables {
    config = merge(yamldecode(file("./configs/data-points-model/dev.yaml")).azure_devops, {
      management = {
        branch_policies    = true
        branch_permissions = true
      }
      branch_policy = merge(yamldecode(file("./configs/data-points-model/dev.yaml")).azure_devops.branch_policy, {
        required_reviewer_ids         = ["77777777-7777-4777-8777-777777777777"]
        contributors_group_descriptor = "vssgp.test-group"
      })
    })
  }
  assert {
    condition = (
      length(data.azuredevops_environment.approval) == 0 &&
      length(azuredevops_pipeline_authorization.managed_approval) == 0
    )
    error_message = "DSI-owned approval authorization must not trigger Environment lookup or permission writes."
  }
  assert {
    condition = (
      !output.branch_policies_managed &&
      length(azuredevops_branch_policy_min_reviewers.managed) == 0 &&
      length(azuredevops_branch_policy_comment_resolution.managed) == 0 &&
      length(azuredevops_branch_policy_merge_types.managed) == 0 &&
      length(azuredevops_branch_policy_build_validation.managed) == 0 &&
      length(azuredevops_branch_policy_auto_reviewers.managed) == 0 &&
      length(azuredevops_git_permissions.managed) == 0
    )
    error_message = "No policy or branch ACL may be managed for a branch declared pre-existing, even when reviewers and ACL options are enabled."
  }

}

run "explicit_environment_authorization" {
  state_key = "explicit-environment-authorization"
  command   = plan
  module {
    source = "./modules/azdo"
  }
  variables {
    config = merge(yamldecode(file("./configs/data-points-model/dev.yaml")).azure_devops, {
      management = { environment_authorizations = true }
      pipelines = merge(yamldecode(file("./configs/data-points-model/dev.yaml")).azure_devops.pipelines, {
        fabric-glb-automation-sdg-main-release = merge(
          yamldecode(file("./configs/data-points-model/dev.yaml")).azure_devops.pipelines["fabric-glb-automation-sdg-main-release"],
          { authorize_approval = true }
        )
      })
    })
  }
  assert {
    condition = (
      length(data.azuredevops_environment.approval) == 1 &&
      length(azuredevops_pipeline_authorization.managed_approval) == 1
    )
    error_message = "Explicit opt-in must still manage Environment authorization for the release pipeline only."
  }
}

run "authorize_only_owned_variable_groups" {
  state_key = "owned-variable-group-authorization"
  command   = plan
  module {
    source = "./modules/azdo_variable_groups"
  }
  variables {
    project_id        = "44444444-4444-4444-8444-444444444444"
    referenced_groups = ["shared-group", "owned-group"]
    pipeline_ids      = { build = 123, release = 456 }
    groups = {
      owned-group = { variables = { environment = "DEV" } }
    }
  }
  assert {
    condition = (
      contains(keys(data.azuredevops_variable_group.existing), "shared-group") &&
      contains(keys(output.ids), "shared-group") &&
      toset(keys(azuredevops_pipeline_authorization.managed)) == toset(["owned-group/build", "owned-group/release"])
    )
    error_message = "Shared groups must remain readable but only owned groups may receive pipeline authorization writes."
  }
}

run "shared_only_variable_groups_have_no_authorization_writes" {
  state_key = "shared-only-variable-group-authorization"
  command   = plan
  module {
    source = "./modules/azdo_variable_groups"
  }
  variables {
    project_id        = "44444444-4444-4444-8444-444444444444"
    referenced_groups = ["shared-group"]
    pipeline_ids      = { build = 123 }
    groups            = {}
  }
  assert {
    condition = (
      length(azuredevops_pipeline_authorization.managed) == 0 &&
      contains(keys(output.ids), "shared-group")
    )
    error_message = "Referencing only shared groups must not create any pipeline authorization resources."
  }
}

run "disabled_azdo_categories_use_existing_pipelines" {
  state_key = "disabled-azdo-categories"
  command   = plan
  module {
    source = "./modules/azdo"
  }
  variables {
    config = merge(yamldecode(file("./configs/data-points-model/dev.yaml")).azure_devops, {
      management = {
        branches                           = false
        scaffold_files                     = false
        pipelines                          = false
        branch_policies                    = false
        branch_permissions                 = false
        template_repository_authorizations = false
        environment_authorizations         = false
        additional_authorizations          = false
      }
      repository = merge(yamldecode(file("./configs/data-points-model/dev.yaml")).azure_devops.repository, {
        existing_branches = []
      })
      branch_policy = merge(yamldecode(file("./configs/data-points-model/dev.yaml")).azure_devops.branch_policy, {
        required_reviewer_ids         = ["77777777-7777-4777-8777-777777777777"]
        contributors_group_descriptor = "vssgp.test-group"
      })
      pipelines = merge(yamldecode(file("./configs/data-points-model/dev.yaml")).azure_devops.pipelines, {
        fabric-glb-automation-sdg-main-release = {
          yaml_path          = "devops/azdo-fabric-main-release.yml"
          authorize_approval = true
        }
      })
      additional_authorizations = {
        sonar = {
          resource_id = "55555555-5555-4555-8555-555555555555"
          type        = "endpoint"
          pipelines   = ["fabric-glb-automation-sdg-pr-code-review"]
        }
      }
    })
  }
  assert {
    condition = (
      length(azuredevops_git_repository_branch.project) == 0 &&
      length(azuredevops_git_repository_file.scaffold) == 0 &&
      length(azuredevops_build_definition.this) == 0 &&
      length(data.azuredevops_build_definition.existing) == 3 &&
      alltrue([for id in values(output.pipeline_ids) : tonumber(id) == 300])
    )
    error_message = "Disabled branches, scaffold and pipelines must create nothing and retain pipeline IDs through lookups."
  }
  assert {
    condition = (
      length(azuredevops_branch_policy_min_reviewers.managed) == 0 &&
      length(azuredevops_branch_policy_comment_resolution.managed) == 0 &&
      length(azuredevops_branch_policy_merge_types.managed) == 0 &&
      length(azuredevops_branch_policy_build_validation.managed) == 0 &&
      length(azuredevops_branch_policy_auto_reviewers.managed) == 0 &&
      length(azuredevops_git_permissions.managed) == 0 &&
      length(azuredevops_pipeline_authorization.templates) == 0 &&
      length(azuredevops_pipeline_authorization.managed_approval) == 0 &&
      length(azuredevops_pipeline_authorization.additional) == 0 &&
      length(data.azuredevops_environment.approval) == 0 &&
      length(data.azuredevops_git_repository.templates) == 0
    )
    error_message = "Disabled policies, ACLs and authorizations must not write or look up unused protected resources."
  }
}

run "variable_groups_lookup_only" {
  state_key = "variable-groups-lookup-only"
  command   = plan
  module {
    source = "./modules/azdo_variable_groups"
  }
  variables {
    project_id               = "44444444-4444-4444-8444-444444444444"
    referenced_groups        = ["shared-group"]
    pipeline_ids             = { build = 123 }
    groups                   = { owned-group = { variables = { environment = "DEV" } } }
    manage_groups            = false
    authorize_managed_groups = false
    authorize_shared_groups  = false
  }
  assert {
    condition = (
      length(azuredevops_variable_group.this) == 0 &&
      length(azuredevops_pipeline_authorization.managed) == 0 &&
      toset(keys(data.azuredevops_variable_group.existing)) == toset(["shared-group", "owned-group"]) &&
      toset(keys(output.ids)) == toset(["shared-group", "owned-group"])
    )
    error_message = "Disabled group management must resolve both declared and shared groups without creating groups or grants."
  }
}

run "shared_variable_group_authorization_opt_in" {
  state_key = "shared-group-authorization-opt-in"
  command   = plan
  module {
    source = "./modules/azdo_variable_groups"
  }
  variables {
    project_id               = "44444444-4444-4444-8444-444444444444"
    referenced_groups        = ["shared-group", "owned-group"]
    pipeline_ids             = { build = 123 }
    groups                   = { owned-group = { variables = { environment = "DEV" } } }
    authorize_managed_groups = false
    authorize_shared_groups  = true
  }
  assert {
    condition     = toset(keys(azuredevops_pipeline_authorization.managed)) == toset(["shared-group/build"])
    error_message = "Shared-group authorization must be explicit and independent of declared-group authorization."
  }
}

run "lookup_groups_can_manage_authorizations" {
  state_key = "lookup-groups-with-authorization"
  command   = plan
  module {
    source = "./modules/azdo_variable_groups"
  }
  variables {
    project_id        = "44444444-4444-4444-8444-444444444444"
    referenced_groups = ["owned-group"]
    pipeline_ids      = { build = 123 }
    groups            = { owned-group = { variables = { environment = "DEV" } } }
    manage_groups     = false
  }
  assert {
    condition = (
      length(azuredevops_variable_group.this) == 0 &&
      toset(keys(azuredevops_pipeline_authorization.managed)) == toset(["owned-group/build"]) &&
      azuredevops_pipeline_authorization.managed["owned-group/build"].resource_id == "200"
    )
    error_message = "Group ownership and pipeline access must remain independent controls."
  }
}

run "root_read_only_azdo_retains_fabric_provisioning" {
  state_key = "root-read-only-azdo"
  command   = apply
  variables {
    environment = "DEV"
    config_path = "./tests/fixtures/azdo-read-only.yaml"
  }
  assert {
    condition = (
      length(local.azdo_existing_branches) == 0 &&
      length(local.notebook_git_files) > 0 &&
      length(azuredevops_git_repository_file.notebook) == 0 &&
      length(module.azdo["project"].managed_branch_names) == 0 &&
      length(module.azdo["project"].scaffold_paths) == 0 &&
      length(output.azdo_pipeline_ids) == 1 &&
      toset(keys(output.azdo_variable_group_ids)) == toset(["shared-group", "generated-group"]) &&
      length(output.notebook_ids) == 1
    )
    error_message = "Root controls must skip branch imports and Git notebook writes while preserving AZDO lookups and Fabric provisioning."
  }
  assert {
    condition = (
      local.fabric_variables.devWarehouse_wh_readonlyId == output.warehouse_ids["wh_readonly"] &&
      local.fabric_variables.devWarehouse_wh_readonlyName == "wh_readonly" &&
      local.fabric_variables.devWarehouse_wh_readonlyWorkspaceId == output.workspace_id
    )
    error_message = "Warehouses must export the same per-resource ID, name and workspace patterns as lakehouses."
  }
}

run "legacy_azdo_management_defaults" {
  state_key = "management-transition"
  command   = apply
  module {
    source = "./modules/azdo"
  }
  variables {
    config = merge(yamldecode(file("./configs/data-points-model/dev.yaml")).azure_devops, {
      management = null
    })
  }
}

run "explicit_management_preserves_legacy_resources" {
  state_key = "management-transition"
  command   = plan
  module {
    source = "./modules/azdo"
  }
  variables {
    config = yamldecode(file("./configs/data-points-model/dev.yaml")).azure_devops
  }
  assert {
    condition = (
      length(azuredevops_build_definition.this) == 3 &&
      length(azuredevops_pipeline_authorization.templates) == 3 &&
      !output.branch_policies_managed &&
      length(azuredevops_pipeline_authorization.managed_approval) == 0
    )
    error_message = "Explicit sample controls must preserve the successfully deployed legacy resource selection."
  }
}

run "integrated_dev_repeat_plan" {
  state_key = "integrated-dev"
  command   = plan
  override_resource {
    target = module.azdo["project"].azuredevops_git_repository_branch.project["feature/fet-1"]
    values = { id = "33333333-3333-4333-8333-333333333333:feature/fet-1" }
  }
  override_resource {
    target = module.azdo["project"].azuredevops_git_repository_branch.project["develop"]
    values = { id = "33333333-3333-4333-8333-333333333333:develop" }
  }
  variables {
    environment = "DEV"
  }
  assert {
    condition = (
      length(output.azdo_pipeline_ids) == 3 &&
      length(output.azdo_variable_group_ids) == 3
    )
    error_message = "A repeated DEV plan must retain the deployed pipeline and variable group identities."
  }
}

run "reject_case_colliding_variable_names" {
  state_key = "case-colliding-variables"
  command   = plan
  module {
    source = "./modules/azdo_variable_groups"
  }
  variables {
    project_id        = "44444444-4444-4444-8444-444444444444"
    referenced_groups = ["test-group"]
    pipeline_ids      = {}
    groups = {
      test-group = {
        variables = {
          devlakehouseName = "first"
          devLakehouseName = "second"
        }
      }
    }
  }
  expect_failures = [var.groups]
}

run "workspace_capacity_validation_default" {
  state_key = "workspace-capacity-default"
  command   = plan
  module {
    source = "./modules/workspace"
  }
  variables {
    name = "Existing Workspace"
  }
  assert {
    condition     = data.fabric_workspace.this.skip_capacity_state_validation == false
    error_message = "Workspace reads must retain capacity state validation unless explicitly opted out."
  }
}

run "workspace_capacity_validation_opt_out" {
  state_key = "workspace-capacity-opt-out"
  command   = plan
  module {
    source = "./modules/workspace"
  }
  variables {
    name                           = "Existing Workspace"
    skip_capacity_state_validation = true
  }
  assert {
    condition     = data.fabric_workspace.this.skip_capacity_state_validation == true
    error_message = "Explicit opt-out must reach the provider workspace data source."
  }
}

run "omit_unassigned_workspace_capacity" {
  state_key = "unassigned-capacity-export"
  command   = apply
  variables {
    environment = "DEV"
    config_path = "./tests/fixtures/azdo-read-only.yaml"
  }
  override_data {
    target = module.workspace["Existing Workspace"].data.fabric_workspace.this
    values = {
      id           = "11111111-1111-4111-8111-111111111111"
      display_name = "Existing Workspace"
      capacity_id  = null
    }
  }
  assert {
    condition = (
      !contains(keys(local.fabric_variables), "workspace_Existing_Workspace_capacity_id") &&
      !contains(keys(local.fabric_variables), "devWorkspace_Existing_WorkspaceCapacityId") &&
      alltrue([for value in values(local.fabric_variables) : value != null])
    )
    error_message = "An unassigned capacity must be omitted rather than exported as a null or fabricated ID."
  }
}
