locals {
  azdo_existing_branches = local.manage_azdo && try(local.azdo.management.branches, true) ? toset(try(local.azdo.repository.existing_branches, [])) : toset([])
}

# Keep import metadata available at plan time, independent of workspace changes.
data "azuredevops_git_repository" "branch_repository" {
  for_each = local.manage_azdo ? { project = local.azdo } : {}

  project_id = each.value.project_id
  name       = each.value.repository.name
}

import {
  for_each = local.azdo_existing_branches

  to = module.azdo["project"].azuredevops_git_repository_branch.project[each.key]
  id = "${data.azuredevops_git_repository.branch_repository["project"].id}:${each.key}"
}
