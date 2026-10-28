############################################################
# modules/repository
#
# Provisions the environment-agnostic, project-level AZDO
# artifacts: the Git repository, its starter scaffolding, branch
# policies and the CI pipeline definition. Applied once per
# project from environments/shared (see backend.tf / README.md
# "State isolation strategy").
############################################################

# The repository is created outside Terraform; it is only referenced here.
data "azuredevops_git_repository" "this" {
  project_id = var.azdo_project_id
  name       = var.repository_name
}

# ---- Starter scaffolding, committed on top of the initial empty commit ----

resource "azuredevops_git_repository_file" "readme" {
  repository_id       = data.azuredevops_git_repository.this.id
  branch               = "refs/heads/${var.default_branch}"
  file                 = "README.md"
  content              = templatefile("${path.module}/templates/README.md.tftpl", {
    display_name                  = var.display_name
    technical_owner                = var.technical_owner
    business_owner                 = var.business_owner
    itsm_ticket                    = coalesce(var.itsm_ticket, "n/a")
    environments                    = join(", ", var.target_environments)
    default_branch                  = var.default_branch
    min_reviewers                   = var.min_reviewers
    ci_yaml_path                    = var.ci_yaml_path
    cd_yaml_path                    = var.cd_yaml_path
    # sonarqube_service_connection    = var.sonarqube_service_connection
  })
  commit_message       = "chore: scaffold README (managed by dda-iac-terraform-azdo)"
  overwrite_on_create = true
}

resource "azuredevops_git_repository_file" "gitignore" {
  repository_id       = data.azuredevops_git_repository.this.id
  branch               = "refs/heads/${var.default_branch}"
  file                 = ".gitignore"
  content              = templatefile("${path.module}/templates/gitignore.tftpl", {})
  commit_message       = "chore: scaffold .gitignore"
  overwrite_on_create = true

  depends_on = [azuredevops_git_repository_file.readme]
}

resource "azuredevops_git_repository_file" "codeowners" {
  count = var.require_codeowners ? 1 : 0

  repository_id       = data.azuredevops_git_repository.this.id
  branch               = "refs/heads/${var.default_branch}"
  file                 = "CODEOWNERS"
  content              = templatefile("${path.module}/templates/CODEOWNERS.tftpl", {
    codeowners_emails = var.codeowners_emails
  })
  commit_message       = "chore: scaffold CODEOWNERS"
  overwrite_on_create = true

  depends_on = [azuredevops_git_repository_file.gitignore]
}

resource "azuredevops_git_repository_file" "folders" {
  for_each = toset(var.initial_folders)

  repository_id       = data.azuredevops_git_repository.this.id
  branch               = "refs/heads/${var.default_branch}"
  file                 = "${each.value}/.gitkeep"
  content              = ""
  commit_message       = "chore: scaffold ${each.value}/ folder"
  overwrite_on_create = true

  depends_on = [azuredevops_git_repository_file.codeowners]
}

resource "azuredevops_git_repository_file" "ci_pipeline_yaml" {
  repository_id       = data.azuredevops_git_repository.this.id
  branch               = "refs/heads/${var.default_branch}"
  file                 = var.ci_yaml_path
  content              = templatefile("${path.module}/templates/azure-pipelines-ci.yml.tftpl", {
    display_name                  = var.display_name
    default_branch                 = var.default_branch
    agent_pool_name                = var.agent_pool_name
    variable_group_name            = "${var.repository_name}-vg" # aligned with modules/variable_group naming
    # sonarqube_service_connection   = var.sonarqube_service_connection
  })
  commit_message       = "chore: scaffold CI pipeline definition"
  overwrite_on_create = true

  depends_on = [azuredevops_git_repository_file.folders]
}

resource "azuredevops_git_repository_file" "cd_pipeline_yaml" {
  repository_id       = data.azuredevops_git_repository.this.id
  branch               = "refs/heads/${var.default_branch}"
  file                 = var.cd_yaml_path
  content              = templatefile("${path.module}/templates/azure-pipelines-cd.yml.tftpl", {
    display_name          = var.display_name
    default_branch         = var.default_branch
    agent_pool_name        = var.agent_pool_name
    variable_group_name    = "${var.repository_name}-vg"
    environment_names       = var.environment_names
  })
  commit_message       = "chore: scaffold CD/promotion pipeline definition"
  overwrite_on_create = true

  depends_on = [azuredevops_git_repository_file.ci_pipeline_yaml]
}

# ---- Branch policies (SDG_Fabric_Automation.pdf §6C.5 "Pull Request policy") ----

resource "azuredevops_branch_policy_min_reviewers" "this" {
  project_id = var.azdo_project_id

  settings {
    reviewer_count                         = var.min_reviewers
    submitter_can_vote                     = false # no self-approval
    last_pusher_cannot_approve             = true
    allow_completion_with_rejects_or_waits = false
    on_push_reset_approved_votes           = true

    scope {
      repository_id  = data.azuredevops_git_repository.this.id
      repository_ref = "refs/heads/${var.default_branch}"
      match_type      = "Exact"
    }
  }

  depends_on = [azuredevops_git_repository_file.cd_pipeline_yaml]
}

resource "azuredevops_branch_policy_comment_resolution" "this" {
  count      = var.require_comment_resolution ? 1 : 0
  project_id = var.azdo_project_id

  settings {
    scope {
      repository_id  = data.azuredevops_git_repository.this.id
      repository_ref = "refs/heads/${var.default_branch}"
      match_type      = "Exact"
    }
  }
}

resource "azuredevops_branch_policy_merge_types" "this" {
  count      = var.squash_merge_only ? 1 : 0
  project_id = var.azdo_project_id

  settings {
    allow_squash                   = true
    allow_rebase_and_fast_forward  = false
    allow_basic_no_fast_forward    = false
    allow_rebase_with_merge        = false

    scope {
      repository_id  = data.azuredevops_git_repository.this.id
      repository_ref = "refs/heads/${var.default_branch}"
      match_type      = "Exact"
    }
  }
}

# NOTE: the "build validation" branch policy (which wires the CI
# build definition in as a required PR check) is created by
# modules/pipeline instead of here, to avoid a circular dependency
# (the policy needs the build definition's id, and the build
# definition needs this repository's id). See environments/shared
# for how the two modules are composed.

# ---- Prevent direct pushes to the protected branch (§I.1 / §6C.5) ----
# Identity/group management is DSI-owned (§I.3); this repo only
# references the descriptor DSI provisions for the broad
# "direct push" principal it must restrict.
#
# Permission keys are validated by Azure DevOps at apply time (this
# resource's `permissions` argument is a free-form map, so
# `terraform validate` cannot catch a wrong key -- only the real
# permission namespace can). There is no separate "delete branch"
# permission at this scope: branch deletion via push is already
# covered by GenericContribute, denied below.
resource "azuredevops_git_permissions" "protect_default_branch" {
  count = var.block_direct_push_to_main && var.contributors_group_descriptor != null ? 1 : 0

  project_id    = var.azdo_project_id
  repository_id = data.azuredevops_git_repository.this.id
  principal     = var.contributors_group_descriptor
  branch_name   = var.default_branch

  # false: merge with whatever other ACEs already exist for this
  # principal at this scope, rather than replacing the entire set --
  # we only want to add these specific Deny entries, never wipe
  # unrelated permissions this group may hold elsewhere.
  replace = false

  permissions = {
    GenericContribute = "Deny" # no direct push (also covers branch deletion via push); changes land exclusively via reviewed PR
    ForcePush          = "Deny"
    PolicyExempt        = "Deny" # cannot bypass branch policies
  }
}
