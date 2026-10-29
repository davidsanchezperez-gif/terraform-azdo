############################################################
# main.tf (root)
#
# Two composition modes, selected by var.environment:
#
#   var.environment == ""   -> SHARED/BOOTSTRAP layer: creates the
#                               environment-agnostic, project-level
#                               artifacts (repository, scaffolding,
#                               branch policies, CI/CD pipeline
#                               definitions) exactly once per
#                               project. Applied from
#                               environments/shared.
#
#   var.environment == "DEV|QUA|PRD" -> ENVIRONMENT layer: creates
#                               the environment-scoped artifacts

# Temporary: feature branch created off the repository's default branch
# (connectivity/permissions test); the folder structure comes from the
# scaffold files below.
# Branch name and local source folder come from config.yaml's
# repository.scaffold block (fabric_glb_automation_sdg project).
locals {
  scaffold_project     = local.all_projects["fabric_glb_automation_sdg"]
  scaffold_branch_name = try(local.scaffold_project.repository.scaffold.branch, "feature/fet-1")
  scaffold_source_dir  = try(local.scaffold_project.repository.scaffold.source_dir, "implementation_repositories")

  # name -> yaml_path, keyed by name so the for_each key stays stable if the
  # list order in config.yaml changes.
  scaffold_pipelines = {
    for p in try(local.scaffold_project.repository.scaffold.pipelines, []) :
    p.name => p.yaml_path
  }

  # Branch the build definitions read their YAML from. Defaults to the
  # scaffold branch (the YAML only exists there until it is merged); set
  # repository.scaffold.pipelines_branch (e.g. "main") once it has landed,
  # so the definitions survive deleting feature/fet-1.
  scaffold_pipelines_branch = try(local.scaffold_project.repository.scaffold.pipelines_branch, local.scaffold_branch_name)
}

resource "azuredevops_git_repository_branch" "feature_fet_1" {
  repository_id = data.azuredevops_git_repository.this.id
  name          = local.scaffold_branch_name
  ref_branch    = data.azuredevops_git_repository.this.default_branch
}

# Repository skeleton mirrored from fabric-enriched-early-warnings-processing
# (configs/, devops/, fabric/ only). Real content is read from
# local.scaffold_source_dir (config.yaml's repository.scaffold.source_dir),
# which mirrors the same folder structure locally. File list is discovered
# automatically -- add/remove files under that folder and re-plan, no need
# to edit this list by hand.
locals {
  # Text files: pushed with their real content via file(). .whl binaries
  # are excluded -- see note below. Files ending in .tftpl are rendered with
  # templatefile() and pushed WITHOUT that suffix, so the key (target path)
  # stays the same as before templating and no state move is needed.
  # Literal `${{ }}` (Azure DevOps expressions) must be written `$${{ }}`
  # inside a .tftpl.
  #
  # If a plain file and its .tftpl twin both exist (e.g. a stale checkout that
  # still has the pre-templating file), the .tftpl wins instead of failing
  # with "Duplicate object key".
  scaffold_text_files_grouped = {
    for f in fileset("${path.module}/${local.scaffold_source_dir}", "**") :
    trimsuffix(f, ".tftpl") => f...
    if !endswith(f, ".whl")
  }
  scaffold_text_files = {
    for target, sources in local.scaffold_text_files_grouped :
    target => try([for s in sources : s if endswith(s, ".tftpl")][0], sources[0])
  }

  # Values substituted into the *.tftpl scaffold files. Defaults reproduce
  # the previously hard-coded content; override per project under
  # config.yaml's repository.scaffold.parameters.
  scaffold_params = try(local.scaffold_project.repository.scaffold.parameters, {})
  scaffold_template_vars = {
    agent_pool               = try(local.scaffold_params.agent_pool, var.shared_agent_pool_name)
    variable_groups          = try(local.scaffold_params.variable_groups, ["fabric-common-deployment", "fabric-common-glb-automation-sdg-deployment", "fabric-glb-automation-sdg-deployment"])
    approval_environment     = try(local.scaffold_params.approval_environment, "fabric-approval-glb-automation-sdg")
    build_pipeline_name      = try(local.scaffold_params.build_pipeline_name, "fabric-glb-automation-sdg-main-build")
    sonar_service_connection = try(local.scaffold_params.sonar_service_connection, "DDA-sqbe")
    key_vault_url            = try(local.scaffold_params.key_vault_url, "https://kv-bdso-data-enr-dev-01.vault.azure.net/")
  }

  # Binary libraries (.whl): azuredevops_git_repository_file's `content`
  # is a plain string. file() rejects non-UTF8 bytes, and filebase64()
  # would just commit the base64 text instead of the real binary (the
  # provider never decodes it) -- so these can't go through this
  # resource. Not implemented; publish them via an artifact feed or a
  # one-off manual push instead.
  # scaffold_binary_files_unsupported = [
  #   "fabric/DE_ENR_ENV_EarlyWarningsDefault.Environment/Libraries/CustomLibraries/custom_monitoring-1.5.2-py3-none-any.whl",
  #   "fabric/DE_ENR_ENV_EarlyWarningsDefault.Environment/Libraries/CustomLibraries/data_lineage_framework-3.0.2-py3-none-any.whl",
  #   "fabric/DE_ENR_ENV_EarlyWarningsDefault.Environment/Libraries/CustomLibraries/dq_framework-2.0.0-py3-none-any.whl",
  #   "fabric/DE_ENR_ENV_EarlyWarningsDefault.Environment/Libraries/CustomLibraries/functional_testing-0.0.1b89-py3-none-any.whl",
  #   "fabric/DE_ENR_ENV_EarlyWarningsDefault.Environment/Libraries/CustomLibraries/medallion_framework-1.0.11b8-py3-none-any.whl",
  #   "fabric/DE_ENR_ENV_EarlyWarningsDefault.Environment/Libraries/CustomLibraries/workerFactory-0.2.4b16-py3-none-any.whl",
  # ]
}

resource "azuredevops_git_repository_file" "scaffold" {
  for_each = local.scaffold_text_files

  repository_id = data.azuredevops_git_repository.this.id
  branch        = "refs/heads/${azuredevops_git_repository_branch.feature_fet_1.name}"
  file          = each.key
  content = (
    endswith(each.value, ".tftpl")
    ? templatefile("${path.module}/${local.scaffold_source_dir}/${each.value}", local.scaffold_template_vars)
    : file("${path.module}/${local.scaffold_source_dir}/${each.value}")
  )
  commit_message      = "chore: scaffold ${each.key} (mirrored from fabric-enriched-early-warnings-processing)"
  overwrite_on_create = true

  # commit_message is Optional+Computed: AZDO's read-back of "the file's
  # last commit message" can desync from config once many files share a
  # branch (concurrent pushes across for_each), causing a perpetual diff
  # on every plan. Ignore it once created.
  lifecycle {
    ignore_changes = [commit_message]
  }
}

# Build definitions created from the YAML files pushed to devops/ above.
# List comes from config.yaml's repository.scaffold.pipelines; points at
# scaffold_branch_name since the YAML only exists there until merged to main.
resource "azuredevops_build_definition" "scaffold" {
  for_each = local.scaffold_pipelines

  project_id = var.azdo_project_id
  name       = each.key
  path       = "\\"

  ci_trigger {
    use_yaml = true
  }

  # No pull_request_trigger block: Azure DevOps rejects a PullRequest
  # trigger on TfsGit (Azure Repos Git) repositories -- PR validation for
  # this repo type is wired via branch policies instead (see
  # modules/pipeline's azuredevops_branch_policy_build_validation), not
  # via the build definition's own trigger settings. The PR YAML
  # (azdo-fabric-main-build-pr.yml) still runs through its own `pr:` key
  # once that policy exists.

  repository {
    repo_type   = "TfsGit"
    repo_id     = data.azuredevops_git_repository.this.id
    branch_name = local.scaffold_pipelines_branch
    yml_path    = each.value
  }

  depends_on = [azuredevops_git_repository_file.scaffold]
}

# ---------------------------------------------------------------
# Roadmap (uncomment in order, one step at a time):
#   1. [ACTIVE] feature/fet-1 branch + devops/configs/fabric scaffold +
#      build definitions from devops/*.yml (above).
#   2. module.repository: branch policies
#      -- needs config.yaml's branch_policy block uncommented.
#   3. module.pipeline: generic CI/CD build definitions (superseding the
#      ad hoc azuredevops_build_definition.scaffold above)
#      -- needs config.yaml's pipeline block uncommented.
#   4. module.service_connection: per-environment AzureRM service connection
#      -- needs config.yaml's service_connection block + real
#         azure_subscription_name/client_id, and TF_VAR_platform_subscription_id
#         / TF_VAR_azure_tenant_id from env0.
#   5. module.variable_group: Key Vault-linked variable group
#      -- needs config.yaml's variable_group block + the real Key Vault name.
#   6. module.environment: AZDO Environment + approval gate
#      -- needs config.yaml's environments block (approvers for PRD).
#   7. cross_workspace_links (config.yaml only, no Terraform resource):
#      declares the Fabric workspace this project's pipelines deploy into,
#      mirrored on the dda-iac-terraform-fabric side.
# ---------------------------------------------------------------

#                               (service connection, Key
#                               Vault-linked variable group, AZDO
#                               Environment + approval gate) for
#                               every project that targets that
#                               environment. Applied from
#                               environments/<env>.
#
# See backend.tf and docs/ARCHITECTURE.md "State isolation
# strategy" for the rationale.
############################################################

locals {
  is_shared_apply = var.environment == ""
}

# ---- Naming, computed for every (project, environment) pair this ----
# ---- config declares, regardless of which layer is applying.     ----
# Pure computation, no resources -- safe to instantiate from both the
# shared and the per-environment roots without any conflict.
# module "naming_env" {
#   source = "./modules/naming"
#   for_each = local.project_env_pairs
#   layer       = each.value.project.layer
#   project_key = each.value.project_key
#   environment = each.value.environment
#   common_tags = local.common_tags
# }
#
# locals {
#   environment_names_by_project = {
#     for project_key, _ in local.all_projects : project_key => {
#       for key, pair in local.project_env_pairs :
#       pair.environment => module.naming_env[key].prefix
#       if pair.project_key == project_key
#     }
#   }
# }
#
# =========================================================
# SHARED / BOOTSTRAP LAYER
# =========================================================

# module "repository" {
#   source = "./modules/repository"
#   for_each = local.is_shared_apply ? local.all_projects : {}
#   azdo_project_id = var.azdo_project_id
#   repository_name = each.value.repository.name
#   default_branch  = try(each.value.repository.default_branch, "main")
#   display_name    = try(each.value.display_name, each.key)
#   technical_owner = each.value.technical_owner
#   business_owner  = each.value.business_owner
#   itsm_ticket     = try(each.value.itsm_ticket, null)
#   min_reviewers                  = try(each.value.branch_policy.min_reviewers, 2)
#   require_codeowners             = try(each.value.branch_policy.require_codeowners, true)
#   block_direct_push_to_main      = try(each.value.branch_policy.block_direct_push_to_main, true)
#   squash_merge_only              = try(each.value.branch_policy.squash_merge_only, true)
#   require_comment_resolution     = try(each.value.branch_policy.require_comment_resolution, true)
#   contributors_group_descriptor  = try(each.value.branch_policy.contributors_group_descriptor, null)
#   codeowners_emails              = try(each.value.branch_policy.codeowners_emails, [each.value.technical_owner])
#   ci_yaml_path    = try(each.value.pipeline.ci.yaml_path, "pipelines/azure-pipelines-ci.yml")
#   cd_yaml_path    = try(each.value.pipeline.cd.yaml_path, "pipelines/azure-pipelines-cd.yml")
#   agent_pool_name = try(each.value.pipeline.ci.agent_pool, var.shared_agent_pool_name)
#   target_environments = each.value.target_environments
#   environment_names   = {} # simplified: module.naming_env/project_env_pairs not active yet (needs variable_group.key_vault)
#   tags = merge(local.common_tags, { "project" = each.key, "environment" = "shared" })
#   # Reverted: creates README/.gitignore/CODEOWNERS/folders/CI/CD yaml on
#   # main, which we don't want yet. See azuredevops_branch_policy_*
#   # ad hoc resources below for branch policies only, with no file writes.
# }

# Branch policies only (no file scaffolding on main). Values from
# config.yaml's repository.branch_policy block.
locals {
  scaffold_branch_policy  = try(local.scaffold_project.branch_policy, {})
  # main already carries these policies via an inherited/project-level
  # policy (confirmed in the AZDO UI); creating the same policy type again
  # at repo+branch scope on main is rejected ("update is rejected by
  # policy"). Scope ours to branch_policy.branch instead (develop).
  scaffold_policy_branch = try(local.scaffold_branch_policy.branch, try(local.scaffold_project.repository.default_branch, "main"))
}

resource "azuredevops_branch_policy_min_reviewers" "scaffold" {
  project_id = var.azdo_project_id

  settings {
    reviewer_count                         = try(local.scaffold_branch_policy.min_reviewers, 2)
    submitter_can_vote                     = false
    last_pusher_cannot_approve             = true
    allow_completion_with_rejects_or_waits = false
    on_push_reset_approved_votes           = true

    scope {
      repository_id  = data.azuredevops_git_repository.this.id
      repository_ref = "refs/heads/${local.scaffold_policy_branch}"
      match_type      = "Exact"
    }
  }
}

resource "azuredevops_branch_policy_comment_resolution" "scaffold" {
  count      = try(local.scaffold_branch_policy.require_comment_resolution, true) ? 1 : 0
  project_id = var.azdo_project_id

  settings {
    scope {
      repository_id  = data.azuredevops_git_repository.this.id
      repository_ref = "refs/heads/${local.scaffold_policy_branch}"
      match_type      = "Exact"
    }
  }
}

resource "azuredevops_branch_policy_merge_types" "scaffold" {
  count      = try(local.scaffold_branch_policy.squash_merge_only, true) ? 1 : 0
  project_id = var.azdo_project_id

  settings {
    allow_squash                  = true
    allow_rebase_and_fast_forward = false
    allow_basic_no_fast_forward   = false
    allow_rebase_with_merge       = false

    scope {
      repository_id  = data.azuredevops_git_repository.this.id
      repository_ref = "refs/heads/${local.scaffold_policy_branch}"
      match_type      = "Exact"
    }
  }
}

# Build validation: the code-review pipeline (pr-code-review) is a required
# check on every PR into the policy branch (demo feedback 2026-10-27).
# Pipeline is picked by name from repository.scaffold.pipelines.
locals {
  scaffold_build_validation_pipeline = try(local.scaffold_branch_policy.build_validation_pipeline, null)
}

resource "azuredevops_branch_policy_build_validation" "scaffold" {
  count      = local.scaffold_build_validation_pipeline != null ? 1 : 0
  project_id = var.azdo_project_id

  settings {
    display_name        = "Code review - ${local.scaffold_build_validation_pipeline}"
    build_definition_id = azuredevops_build_definition.scaffold[local.scaffold_build_validation_pipeline].id
    valid_duration      = 720 # minutes; forces a fresh run if the PR goes stale

    scope {
      repository_id  = data.azuredevops_git_repository.this.id
      repository_ref = "refs/heads/${local.scaffold_policy_branch}"
      match_type     = "Exact"
    }
  }

  lifecycle {
    precondition {
      condition     = contains(keys(local.scaffold_pipelines), local.scaffold_build_validation_pipeline)
      error_message = "branch_policy.build_validation_pipeline must match a name in repository.scaffold.pipelines."
    }
  }
}

# Optional mandatory approval by the repository owner / designated reviewer.
# Off unless branch_policy.required_reviewer_ids is non-empty. Values are
# Azure DevOps identity IDs (not emails: the API does not resolve emails; same
# constraint as D-10), supplied as an input from the ITSM request.
locals {
  scaffold_required_reviewer_ids = try(local.scaffold_branch_policy.required_reviewer_ids, [])
}

resource "azuredevops_branch_policy_auto_reviewers" "scaffold" {
  count      = length(local.scaffold_required_reviewer_ids) > 0 ? 1 : 0
  project_id = var.azdo_project_id

  settings {
    auto_reviewer_ids          = local.scaffold_required_reviewer_ids
    minimum_number_of_reviewers = 1
    submitter_can_vote         = false
    message                    = "Required approval from the repository owner / designated reviewer."

    scope {
      repository_id  = data.azuredevops_git_repository.this.id
      repository_ref = "refs/heads/${local.scaffold_policy_branch}"
      match_type     = "Exact"
    }
  }
}

# Test-only variable group (no Key Vault link yet -- that needs the
# service connection from step 7, still blocked on real Azure values).
resource "azuredevops_variable_group" "scaffold_test" {
  project_id   = var.azdo_project_id
  name         = try(local.scaffold_project.variable_group_test.name, "fabric-glb-automation-sdg-vg-test")
  description  = "Test variable group (dda-iac-terraform-azdo). Remove once Key Vault linkage is validated."
  allow_access = false

  dynamic "variable" {
    for_each = try(local.scaffold_project.variable_group_test.variables, { "hello" = "world" })
    content {
      name  = variable.key
      value = variable.value
    }
  }
}
#
# # module "pipeline" {
#   source = "./modules/pipeline"
#   for_each = local.is_shared_apply ? local.all_projects : {}
#   azdo_project_id = var.azdo_project_id
#   repository_id   = module.repository[each.key].repository_id
#   repository_name = module.repository[each.key].repository_name
#   default_branch  = module.repository[each.key].default_branch
#   ci_yaml_path  = try(each.value.pipeline.ci.yaml_path, "pipelines/azure-pipelines-ci.yml")
#   cd_yaml_path  = try(each.value.pipeline.cd.yaml_path, "pipelines/azure-pipelines-cd.yml")
#   min_reviewers = try(each.value.branch_policy.min_reviewers, 2)
# }
#
# # =========================================================
# # ENVIRONMENT LAYER (DEV / QUA / PRD)
# # =========================================================
#
# # module "service_connection" {
#   source = "./modules/service_connection"
#   for_each = local.is_shared_apply ? {} : local.project_env_pairs
#   azdo_project_id          = var.azdo_project_id
#   service_connection_name  = "${module.naming_env[each.key].prefix}-sc"
#   azure_subscription_id    = var.platform_subscription_id
#   azure_subscription_name  = try(each.value.project.service_connection.azure_subscription_name, "TO-CONFIRM")
#   azure_tenant_id           = var.azure_tenant_id
#   service_principal_client_id     = try(each.value.project.service_connection.client_id[each.value.environment], "")
#   auth_scheme                      = try(each.value.project.service_connection.auth_scheme, "WorkloadIdentityFederation")
#   service_principal_client_secret = try(var.service_principal_secrets[each.key], null)
#   tags = module.naming_env[each.key].tags
# }
#
# # module "variable_group" {
#   source = "./modules/variable_group"
#   for_each = local.is_shared_apply ? {} : local.project_env_pairs
#   azdo_project_id      = var.azdo_project_id
#   name                   = "${each.value.project.repository.name}-vg"
#   key_vault_name         = each.value.key_vault_name
#   service_endpoint_id    = module.service_connection[each.key].service_endpoint_id
#   secret_names            = each.value.project.variable_group.secrets
#   plain_variables         = { ENVIRONMENT = each.value.environment }
#   allow_access             = try(each.value.project.variable_group.allow_access, false)
# }
#
# module "environment" {
#   source = "./modules/environment"
#
#   for_each = local.is_shared_apply ? {} : local.project_env_pairs
#
#   azdo_project_id  = var.azdo_project_id
#   name             = module.naming_env[each.key].prefix
#   environment_code = each.value.environment
#   approvers        = try(each.value.project.environments[each.value.environment].approvers, [])
#   min_approvers    = try(each.value.project.environments[each.value.environment].min_approvers, 1)
# }
