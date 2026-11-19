terraform {
  required_providers {
    azuredevops = {
      source = "microsoft/azuredevops"
    }
  }
}

removed {
  from = azuredevops_git_repository_file.this
  lifecycle {
    destroy = false
  }
}
