data "azuredevops_git_repository" "this" {
  project_id = var.config.project_id
  name       = var.config.repository.name
}

locals {
  scaffold_dir   = abspath(var.config.repository.scaffold.source_dir)
  scaffold_files = fileset(local.scaffold_dir, "**")
  template_params = merge(var.config.scaffold_parameters, {
    default_branch = var.config.repository.default_branch
    policy_branch  = var.config.branch_policy.branch
  })
  grouped_files = {
    for path in local.scaffold_files : trimsuffix(path, ".tftpl") => path...
    if !endswith(lower(trimsuffix(path, ".tftpl")), ".whl") &&
    !contains(var.config.repository.scaffold.exclude_paths, trimsuffix(path, ".tftpl"))
  }
  selected_files = {
    for target, sources in local.grouped_files :
    target => try([for source in sources : source if endswith(source, ".tftpl")][0], sources[0])
  }
  rendered_files = {
    for target, source in local.selected_files : target => (
      endswith(source, ".tftpl")
      ? templatefile("${local.scaffold_dir}/${source}", local.template_params)
      : file("${local.scaffold_dir}/${source}")
    )
  }
  codeowners = var.config.branch_policy.require_codeowners ? {
    "CODEOWNERS" = "* ${join(" ", var.config.branch_policy.codeowners_emails)}\n"
  } : {}
  files = merge(local.rendered_files, var.generated_files, local.codeowners)
  pipelines_branch = coalesce(
    var.config.repository.scaffold.pipelines_branch,
    var.config.repository.scaffold.branch
  )
  managed_branches = setsubtract(toset([
    var.config.repository.scaffold.branch,
    var.config.branch_policy.branch,
    local.pipelines_branch,
  ]), toset([var.config.repository.default_branch]))
  unmanaged_branches = toset([for branch in var.config.repository.unmanaged_branches : lower(branch)])
  additional_authorizations = merge({}, [
    for name, authorization in var.config.additional_authorizations : {
      for pipeline in authorization.pipelines : "${name}/${pipeline}" => {
        resource_id = authorization.resource_id
        type        = authorization.type
        pipeline    = pipeline
      }
    }
  ]...)
  pipeline_ids = merge(
    { for name, pipeline in azuredevops_build_definition.this : name => pipeline.id },
    { for name, pipeline in data.azuredevops_build_definition.existing : name => pipeline.id }
  )
}

resource "terraform_data" "contract" {
  input = var.config.repository.name

  lifecycle {
    precondition {
      condition     = length(local.scaffold_files) > 0
      error_message = "repository.scaffold.source_dir must contain the initial scaffold."
    }
    precondition {
      condition     = alltrue([for path in local.scaffold_files : !endswith(lower(trimsuffix(path, ".tftpl")), ".whl")])
      error_message = "Wheel provisioning is deferred. Remove .whl files from the text scaffold; git_repository_file cannot upload binary libraries."
    }
    precondition {
      condition     = alltrue([for pipeline in values(var.config.pipelines) : contains(keys(local.files), pipeline.yaml_path)])
      error_message = "Every pipeline yaml_path must exist in the scaffold (plain YAML or .tftpl)."
    }
    precondition {
      condition     = length(setintersection(toset(keys(local.rendered_files)), toset(keys(var.generated_files)))) == 0
      error_message = "Scaffold files must not overwrite generated notebook source paths."
    }
    precondition {
      condition     = !var.config.branch_policy.require_codeowners || length(var.config.branch_policy.codeowners_emails) > 0
      error_message = "require_codeowners needs at least one entry in codeowners_emails. AZDO mandatory approval is separately configured with required_reviewer_ids."
    }
    precondition {
      condition     = alltrue([for path in keys(local.rendered_files) : !can(regex("^fabric/.*\\.Notebook/", path))])
      error_message = "Fabric notebook definitions are generated in step 5. Put source code under code/ or notebooks/ rather than managing the same notebook twice."
    }
  }
}

removed {
  from = azuredevops_git_repository_branch.scaffold
  lifecycle {
    destroy = false
  }
}

removed {
  from = azuredevops_git_repository_branch.policy
  lifecycle {
    destroy = false
  }
}

removed {
  from = azuredevops_git_repository_branch.managed
  lifecycle {
    destroy = false
  }
}

resource "azuredevops_git_repository_branch" "project" {
  for_each = var.config.management.branches ? toset([for branch in local.managed_branches : branch if !contains(local.unmanaged_branches, lower(branch))]) : toset([])

  repository_id = var.repository_id != null ? var.repository_id : data.azuredevops_git_repository.this.id
  name          = each.key
  ref_branch    = "refs/heads/${var.config.repository.default_branch}"

  depends_on = [terraform_data.contract]

  lifecycle {
    prevent_destroy = true
    # The source ref is creation-only and is not restored by provider imports.
    ignore_changes = [ref_branch]
  }
}

resource "azuredevops_git_repository_file" "scaffold" {
  for_each = var.config.management.scaffold_files ? local.files : {}

  repository_id       = data.azuredevops_git_repository.this.id
  branch              = "refs/heads/${var.config.repository.scaffold.branch}"
  file                = each.key
  content             = each.value
  commit_message      = "chore: scaffold ${each.key}"
  overwrite_on_create = false

  depends_on = [azuredevops_git_repository_branch.project]

  lifecycle {
    prevent_destroy = true
    ignore_changes  = [commit_message]
  }
}

resource "azuredevops_build_definition" "this" {
  for_each = var.config.management.pipelines ? var.config.pipelines : {}

  project_id   = var.config.project_id
  name         = each.key
  path         = "\\"
  queue_status = each.value.queue_status

  features {
    skip_first_run = true
  }

  ci_trigger {
    use_yaml = true
  }
  repository {
    repo_type   = "TfsGit"
    repo_id     = data.azuredevops_git_repository.this.id
    branch_name = "refs/heads/${local.pipelines_branch}"
    yml_path    = each.value.yaml_path
  }

  depends_on = [azuredevops_git_repository_file.scaffold]

  lifecycle {
    prevent_destroy = true
  }
}

data "azuredevops_build_definition" "existing" {
  for_each = var.config.management.pipelines ? {} : var.config.pipelines

  project_id = var.config.project_id
  name       = each.key
}

data "azuredevops_git_repository" "templates" {
  count = var.config.management.template_repository_authorizations ? 1 : 0

  project_id = coalesce(var.config.scaffold_parameters.template_project_id, var.config.project_id)
  name       = var.config.scaffold_parameters.template_repository_name
}

resource "azuredevops_pipeline_authorization" "templates" {
  for_each = var.config.management.template_repository_authorizations ? var.config.pipelines : {}

  project_id          = coalesce(var.config.scaffold_parameters.template_project_id, var.config.project_id)
  pipeline_project_id = var.config.project_id
  resource_id         = data.azuredevops_git_repository.templates[0].id
  type                = "repository"
  pipeline_id         = local.pipeline_ids[each.key]

  lifecycle {
    prevent_destroy = true
  }
}

data "azuredevops_environment" "approval" {
  count = var.config.management.environment_authorizations && anytrue([for pipeline in values(var.config.pipelines) : pipeline.authorize_approval]) ? 1 : 0

  project_id = var.config.project_id
  name       = var.config.scaffold_parameters.approval_environment
}

removed {
  from = azuredevops_pipeline_authorization.approval
  lifecycle {
    destroy = false
  }
}

resource "azuredevops_pipeline_authorization" "managed_approval" {
  for_each = { for name, pipeline in var.config.pipelines : name => pipeline if var.config.management.environment_authorizations && pipeline.authorize_approval }

  project_id  = var.config.project_id
  resource_id = data.azuredevops_environment.approval[0].id
  type        = "environment"
  pipeline_id = local.pipeline_ids[each.key]

  lifecycle {
    prevent_destroy = true
  }
}

resource "azuredevops_pipeline_authorization" "additional" {
  for_each = var.config.management.additional_authorizations ? local.additional_authorizations : {}

  project_id  = var.config.project_id
  resource_id = each.value.resource_id
  type        = each.value.type
  pipeline_id = local.pipeline_ids[each.value.pipeline]

  lifecycle {
    prevent_destroy = true
  }
}
