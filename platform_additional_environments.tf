locals {
  platform_additional_configs = {
    for env in try(local.config.additional_fabric_environments, []) :
    env => yamldecode(file("${dirname(var.config_path)}/${lower(env)}.yaml"))
  }

  platform_additional_artifacts = merge({}, [
    for env, config in local.platform_additional_configs : {
      for artifact in config.artifacts : "${env}/${artifact.name}" => merge(artifact, { target_environment = env })
      if contains(["lakehouse", "environment", "notebook", "data_pipeline"], artifact.type)
    }
  ]...)
}

module "platform_additional_lakehouse" {
  source   = "./modules/lakehouse"
  for_each = { for key, artifact in local.platform_additional_artifacts : key => artifact if artifact.type == "lakehouse" }

  name         = each.value.name
  workspace_id = module.workspace[each.value.workspace].id
}

module "platform_additional_environment" {
  source   = "./modules/environment"
  for_each = { for key, artifact in local.platform_additional_artifacts : key => artifact if artifact.type == "environment" }

  name         = each.value.name
  workspace_id = module.workspace[each.value.workspace].id
}

module "platform_additional_data_pipeline" {
  source   = "./modules/data_pipeline"
  for_each = { for key, artifact in local.platform_additional_artifacts : key => artifact if artifact.type == "data_pipeline" }

  name         = each.value.name
  workspace_id = module.workspace[each.value.workspace].id

  depends_on = [module.platform_additional_lakehouse, module.platform_additional_environment]
}

module "platform_additional_notebook" {
  source   = "./modules/notebook"
  for_each = { for key, artifact in local.platform_additional_artifacts : key => artifact if artifact.type == "notebook" }

  name           = each.value.name
  workspace_id   = module.workspace[each.value.workspace].id
  environment_id = module.platform_additional_environment["${each.value.target_environment}/${each.value.environment}"].id
  source_path    = abspath(each.value.source)

  depends_on = [module.platform_additional_lakehouse, module.platform_additional_data_pipeline]
}
