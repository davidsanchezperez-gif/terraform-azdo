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

# Simulate both historical diagnostic role-address formats for retirement.
resource "fabric_deployment_pipeline" "creation_test" {
  for_each     = toset(["processing"])
  display_name = "pl_platform_processing_empty_test"
  description  = "Creation-only test with two empty stages and no workspace assignments."
  stages = [
    { display_name = "DEV", description = "Empty DEV stage.", is_public = false },
    { display_name = "QUA", description = "Empty QUA stage.", is_public = false },
  ]

  lifecycle {
    prevent_destroy = true
  }
}

resource "fabric_deployment_pipeline_role_assignment" "creation_test_admin" {
  for_each = {
    processing                                  = "d8bd2c0a-6023-4000-a0e9-7a1914bafc49"
    "User:d8bd2c0a-6023-4000-a0e9-7a1914bafc49" = "d8bd2c0a-6023-4000-a0e9-7a1914bafc49"
    "User:16c3c641-ec5e-4723-9110-0cac26be3419" = "16c3c641-ec5e-4723-9110-0cac26be3419"
  }
  deployment_pipeline_id = fabric_deployment_pipeline.creation_test["processing"].id
  principal = {
    id   = each.value
    type = "User"
  }
  role = "Admin"

  lifecycle {
    prevent_destroy = true
  }
}

resource "terraform_data" "fabric_dev_workspace_probe" {
  count = 1
  input = "previous probe"
}
