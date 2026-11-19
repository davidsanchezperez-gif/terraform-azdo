terraform {
  required_providers {
    fabric = {
      source = "microsoft/fabric"
    }
  }
}

module "deployment_pipeline" {
  source   = "../../../modules/deployment_pipeline"
  for_each = toset(["pl_platform_lakehouse", "pl_platform_processing"])

  name = each.key
  principal = {
    id   = "11111111-1111-4111-8111-111111111111"
    type = "User"
  }
  stages = [
    for environment in ["FET", "INT", "DEV", "QUA", "PRD"] : {
      display_name = environment
      description  = environment
      is_public    = false
    }
  ]
}

module "active_deployment_pipeline" {
  source   = "../../../modules/deployment_pipeline"
  for_each = toset(["pl_platform_lakehouse_v2", "pl_platform_processing_v2"])

  name = each.key
  principal = {
    id   = "11111111-1111-4111-8111-111111111111"
    type = "User"
  }
  stages = [
    for environment in(each.key == "pl_platform_processing_v2" ? ["DEV", "QUA", "PRD"] : ["FET", "INT", "DEV", "QUA", "PRD"]) : {
      display_name = environment
      description  = environment
      is_public    = false
    }
  ]
}

# Existing diagnostic pipeline, before its single Admin grant becomes a list.
resource "fabric_deployment_pipeline" "creation_test" {
  for_each = {
    processing = yamldecode(file("./configs/platform-automation-processing/dev.yaml")).deployment_pipeline_creation_test
  }

  display_name = each.value.name
  description  = each.value.description
  stages       = each.value.stages

  lifecycle {
    prevent_destroy = true
  }
}

resource "fabric_deployment_pipeline_role_assignment" "creation_test_admin" {
  for_each = fabric_deployment_pipeline.creation_test

  deployment_pipeline_id = each.value.id
  principal = {
    id   = "d8bd2c0a-6023-4000-a0e9-7a1914bafc49"
    type = "User"
  }
  role = "Admin"

  lifecycle {
    prevent_destroy = true
  }
}

output "creation_test_id" {
  value = fabric_deployment_pipeline.creation_test["processing"].id
}

output "creation_test_admin_id" {
  value = fabric_deployment_pipeline_role_assignment.creation_test_admin["processing"].id
}
