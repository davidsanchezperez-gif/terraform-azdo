resource "azuredevops_variable_group" "this" {
  for_each = var.manage_groups ? var.groups : {}

  project_id   = var.project_id
  name         = each.key
  description  = "Managed by dda-iac-terraform-fabric."
  allow_access = false

  dynamic "key_vault" {
    for_each = each.value.key_vault == null ? [] : [each.value.key_vault]
    content {
      name                = key_vault.value.name
      service_endpoint_id = key_vault.value.service_endpoint_id
    }
  }
  dynamic "variable" {
    for_each = each.value.variables
    content {
      name  = variable.key
      value = variable.value
    }
  }
  dynamic "variable" {
    for_each = each.value.key_vault == null ? toset([]) : each.value.key_vault.secret_names
    content {
      name = variable.value
    }
  }

  lifecycle {
    prevent_destroy = true
  }
}

data "azuredevops_variable_group" "existing" {
  for_each = var.manage_groups ? setsubtract(var.referenced_groups, toset(keys(var.groups))) : setunion(var.referenced_groups, toset(keys(var.groups)))

  project_id = var.project_id
  name       = each.value
}

locals {
  group_ids = merge(
    { for name, group in azuredevops_variable_group.this : name => group.id },
    { for name, group in data.azuredevops_variable_group.existing : name => group.id }
  )
  authorizations = merge({}, [
    for group in setunion(
      var.authorize_managed_groups ? toset(keys(var.groups)) : toset([]),
      var.authorize_shared_groups ? setsubtract(var.referenced_groups, toset(keys(var.groups))) : toset([])
      ) : {
      for pipeline in keys(var.pipeline_ids) : "${group}/${pipeline}" => {
        group    = group
        pipeline = pipeline
      }
    }
  ]...)
}

removed {
  from = azuredevops_pipeline_authorization.this
  lifecycle {
    destroy = false
  }
}

resource "azuredevops_pipeline_authorization" "managed" {
  for_each = local.authorizations

  project_id  = var.project_id
  resource_id = local.group_ids[each.value.group]
  type        = "variablegroup"
  pipeline_id = var.pipeline_ids[each.value.pipeline]

  lifecycle {
    prevent_destroy = true
  }
}
