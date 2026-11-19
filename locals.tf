locals {
  config                       = yamldecode(file(var.config_path))
  deployment_pipelines_enabled = try(local.config.deployment_pipelines_enabled, true)

  project_name = local.config.project.name
  layer        = local.config.project.layer

  # Falls back to DEV whenever var.environment arrives empty (e.g. env0's
  # own "environment" variable isn't configured) — matches the workspace
  # currently targeted ("DDA DEV Fabric Automation SDG").
  environment = var.environment != "" ? var.environment : "DEV"

  # Parameters for the current environment ("parameters.<ENV>" block in
  # selected YAML). Currently informational (capacity/admin group are owned
  # and managed by DSI's provisioning automation, not by this repo) — kept
  # for future per-environment settings that this Terraform DOES consume.
  env_params = try(local.config.parameters[local.environment], {})

  # <LAYER><ENV><PROJECT> naming convention (section 6, policy-as-code).
  naming_suffix = upper(replace(local.project_name, "-", ""))
  naming_prefix = "${local.layer}${local.environment}${local.naming_suffix}"

  artifact_types = distinct([for a in local.config.artifacts : a.type])

  artifacts_by_type = {
    for t in local.artifact_types :
    t => [for a in local.config.artifacts : a if a.type == t]
  }

  workspaces_by_name = {
    for a in try(local.artifacts_by_type["workspace"], []) : a.name => a
  }

  azdo        = try(local.config.azure_devops, null)
  manage_azdo = local.azdo != null ? local.environment == local.azdo.management_environment : false

  # Static phase edges are enforced in main.tf; dependency declarations must
  # point backwards in this order rather than being silently ignored.
  artifact_phases = {
    workspace           = 1
    lakehouse           = 40
    warehouse           = 40
    environment         = 41
    data_pipeline       = 42
    notebook            = 50
    deployment_pipeline = 80
  }
  artifacts_by_name = { for a in local.config.artifacts : a.name => a }

  notebook_sources = {
    for a in try(local.artifacts_by_type["notebook"], []) :
    "code/notebooks/${a.name}.py" => file(abspath(a.source))
  }
}
