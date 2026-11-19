resource "fabric_deployment_pipeline" "this" {
  display_name = var.name
  description  = var.description
  stages       = var.stages

  lifecycle {
    prevent_destroy = true
  }
}

moved {
  from = fabric_deployment_pipeline_role_assignment.admin
  to   = fabric_deployment_pipeline_role_assignment.admin[0]
}

resource "fabric_deployment_pipeline_role_assignment" "admin" {
  count = var.principal == null ? 0 : 1

  deployment_pipeline_id = fabric_deployment_pipeline.this.id
  principal              = var.principal
  role                   = "Admin"
}

resource "fabric_deployment_pipeline_role_assignment" "admins" {
  for_each = { for admin in var.admins : "${admin.type}:${lower(admin.id)}" => admin }

  deployment_pipeline_id = fabric_deployment_pipeline.this.id
  principal              = each.value
  role                   = "Admin"

  lifecycle {
    prevent_destroy = true
  }
}