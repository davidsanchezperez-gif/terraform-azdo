terraform {
  required_providers {
    azuredevops = {
      source = "microsoft/azuredevops"
    }
  }
}

module "azdo" {
  source   = "../../../modules/azdo"
  for_each = { project = yamldecode(file("./configs/platform-automation-processing/fet.yaml")).azure_devops }

  config        = each.value
  repository_id = "33333333-3333-4333-8333-333333333333"
  generated_files = {
    "code/notebooks/nb_platform_processing_ingest.py" = file("./notebooks/notebook-content.py")
  }
}
