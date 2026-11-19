terraform {
  required_providers {
    azuredevops = {
      source = "microsoft/azuredevops"
    }
  }
}

resource "azuredevops_git_repository_branch" "managed" {
  for_each = toset(["develop", "feature/fet-1"])

  repository_id = "99f00e3b-5c51-47ad-9de0-8e8ca6a53475"
  name          = each.key
  ref_branch    = "refs/heads/main"

  lifecycle {
    prevent_destroy = true
  }
}
