terraform {
  required_providers {
    azuredevops = {
      source = "microsoft/azuredevops"
    }
  }
}

module "azdo" {
  for_each = toset(["project"])
  source   = "./azdo"
}
