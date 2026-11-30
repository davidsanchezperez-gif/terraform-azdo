removed {
  from = azuredevops_git_repository_branch.retained_platform_develop
  lifecycle {
    destroy = false
  }
}
