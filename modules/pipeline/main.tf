############################################################
# modules/pipeline
#
# CI build definition (gates every PR, §6C.2/§6C.5), CD/promotion
# build definition (deploys through the Environment objects in
# modules/environment), and the branch-policy wiring that makes
# the CI definition a mandatory PR check. Kept separate from
# modules/repository to avoid a circular dependency: this module
# needs the repository's id, and the branch policy here needs
# this module's own build-definition id.
############################################################

resource "azuredevops_build_definition" "ci" {
  project_id = var.azdo_project_id
  name       = "${var.repository_name}-ci"
  path       = "\\"

  ci_trigger {
    use_yaml = true
  }

  # No pull_request_trigger: Azure DevOps rejects a PullRequest trigger on
  # TfsGit repositories. PR validation is wired via
  # azuredevops_branch_policy_build_validation below instead.

  repository {
    repo_type   = "TfsGit"
    repo_id     = var.repository_id
    branch_name = var.default_branch
    yml_path    = var.ci_yaml_path
  }
}

resource "azuredevops_build_definition" "cd" {
  project_id = var.azdo_project_id
  name       = "${var.repository_name}-cd"
  path       = "\\"

  ci_trigger {
    use_yaml = true
  }

  repository {
    repo_type   = "TfsGit"
    repo_id     = var.repository_id
    branch_name = var.default_branch
    yml_path    = var.cd_yaml_path
  }

  # CD only runs after CI has gated the PR and the change is merged;
  # the actual per-environment approval gates live on the AZDO
  # Environment objects consumed by this pipeline's YAML (modules/environment).
  depends_on = [azuredevops_build_definition.ci]
}

# Makes the CI pipeline a mandatory, required check before a PR to
# the protected branch can complete (SDG_Fabric_Automation.pdf
# §6C.5 "Pull Request policy").
resource "azuredevops_branch_policy_build_validation" "ci_required" {
  project_id = var.azdo_project_id

  settings {
    display_name        = "CI - ${var.ci_yaml_path}"
    build_definition_id = azuredevops_build_definition.ci.id
    valid_duration       = 720 # minutes; forces a fresh run if the PR goes stale

    scope {
      repository_id  = var.repository_id
      repository_ref = "refs/heads/${var.default_branch}"
      match_type      = "Exact"
    }
  }
}
