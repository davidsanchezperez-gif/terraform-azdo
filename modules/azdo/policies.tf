locals {
  policy                    = var.config.branch_policy
  externally_owned_branches = toset([for branch in setunion(var.config.repository.existing_branches, var.config.repository.unmanaged_branches) : lower(branch)])
  manage_policy             = var.config.management.branch_policies && !contains(local.externally_owned_branches, lower(local.policy.branch))
}

removed {
  from = azuredevops_branch_policy_min_reviewers.this
  lifecycle {
    destroy = false
  }
}

removed {
  from = azuredevops_branch_policy_comment_resolution.this
  lifecycle {
    destroy = false
  }
}

removed {
  from = azuredevops_branch_policy_merge_types.this
  lifecycle {
    destroy = false
  }
}

removed {
  from = azuredevops_branch_policy_build_validation.this
  lifecycle {
    destroy = false
  }
}

removed {
  from = azuredevops_branch_policy_auto_reviewers.this
  lifecycle {
    destroy = false
  }
}

removed {
  from = azuredevops_git_permissions.policy
  lifecycle {
    destroy = false
  }
}

resource "azuredevops_branch_policy_min_reviewers" "managed" {
  count      = local.manage_policy ? 1 : 0
  project_id = var.config.project_id
  enabled    = true
  blocking   = true

  settings {
    reviewer_count                         = local.policy.min_reviewers
    submitter_can_vote                     = false
    last_pusher_cannot_approve             = true
    allow_completion_with_rejects_or_waits = false
    on_push_reset_approved_votes           = true

    scope {
      repository_id  = data.azuredevops_git_repository.this.id
      repository_ref = "refs/heads/${local.policy.branch}"
      match_type     = "Exact"
    }
  }

  depends_on = [azuredevops_git_repository_branch.project, azuredevops_git_repository_file.scaffold]

  lifecycle {
    prevent_destroy = true
  }
}

resource "azuredevops_branch_policy_comment_resolution" "managed" {
  count      = local.manage_policy && local.policy.require_comment_resolution ? 1 : 0
  project_id = var.config.project_id
  enabled    = true
  blocking   = true

  settings {
    scope {
      repository_id  = data.azuredevops_git_repository.this.id
      repository_ref = "refs/heads/${local.policy.branch}"
      match_type     = "Exact"
    }
  }

  depends_on = [azuredevops_git_repository_branch.project]

  lifecycle {
    prevent_destroy = true
  }
}

resource "azuredevops_branch_policy_merge_types" "managed" {
  count      = local.manage_policy && local.policy.squash_merge_only ? 1 : 0
  project_id = var.config.project_id
  enabled    = true
  blocking   = true

  settings {
    allow_squash                  = true
    allow_rebase_and_fast_forward = false
    allow_basic_no_fast_forward   = false
    allow_rebase_with_merge       = false

    scope {
      repository_id  = data.azuredevops_git_repository.this.id
      repository_ref = "refs/heads/${local.policy.branch}"
      match_type     = "Exact"
    }
  }

  depends_on = [azuredevops_git_repository_branch.project]

  lifecycle {
    prevent_destroy = true
  }
}

resource "azuredevops_branch_policy_build_validation" "managed" {
  count      = local.manage_policy ? 1 : 0
  project_id = var.config.project_id
  enabled    = true
  blocking   = true

  settings {
    display_name        = "Code review - ${local.policy.build_validation_pipeline}"
    build_definition_id = local.pipeline_ids[local.policy.build_validation_pipeline]
    valid_duration      = 720

    scope {
      repository_id  = data.azuredevops_git_repository.this.id
      repository_ref = "refs/heads/${local.policy.branch}"
      match_type     = "Exact"
    }
  }

  depends_on = [azuredevops_git_repository_branch.project]

  lifecycle {
    prevent_destroy = true
  }
}

resource "azuredevops_branch_policy_auto_reviewers" "managed" {
  count      = local.manage_policy && length(local.policy.required_reviewer_ids) > 0 ? 1 : 0
  project_id = var.config.project_id
  enabled    = true
  blocking   = true

  settings {
    auto_reviewer_ids           = local.policy.required_reviewer_ids
    minimum_number_of_reviewers = 1
    submitter_can_vote          = false
    message                     = "Required approval from the repository owner / designated reviewer."

    scope {
      repository_id  = data.azuredevops_git_repository.this.id
      repository_ref = "refs/heads/${local.policy.branch}"
      match_type     = "Exact"
    }
  }

  depends_on = [azuredevops_git_repository_branch.project]

  lifecycle {
    prevent_destroy = true
  }
}

resource "azuredevops_git_permissions" "managed" {
  count = var.config.management.branch_permissions && !contains(local.externally_owned_branches, lower(local.policy.branch)) && local.policy.contributors_group_descriptor != null ? 1 : 0

  project_id    = var.config.project_id
  repository_id = data.azuredevops_git_repository.this.id
  principal     = local.policy.contributors_group_descriptor
  branch_name   = local.policy.branch
  replace       = false

  # Policies reject direct pushes. Denying GenericContribute as well would
  # prevent contributors from completing otherwise valid pull requests.
  permissions = {
    ForcePush    = "Deny"
    PolicyExempt = "Deny"
  }

  depends_on = [azuredevops_branch_policy_min_reviewers.managed]

  lifecycle {
    prevent_destroy = true
  }
}
