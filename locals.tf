############################################################
# locals.tf (root)
#
# config.yaml is the single declarative source of truth for
# *what* gets provisioned (SDG_Fabric_Automation.pdf §2 "Source
# of truth and drift management": GitHub repo + config.yaml is
# the strongest link in the precedence hierarchy). This file
# only *reads* it; schema validation happens earlier in the
# pipeline (scripts/validate_config.py, §8 "config.yaml
# contract"), so a malformed file fails fast before Terraform
# ever runs.
############################################################

locals {
  raw_config     = yamldecode(file(var.config_file))
  schema_version = local.raw_config.schema_version

  # Map keyed by logical project code, e.g. "fabric_glb_automation_sdg".
  projects = local.raw_config.projects

  # Shared/bootstrap layer: every project, regardless of environment.
  all_projects = local.projects

  common_tags = merge(
    {
      "managed-by"        = "terraform"
      "source-repository" = "dda-iac-terraform-azdo"
      "schema-version"    = local.schema_version
    },
    var.additional_tags
  )
}

# project_env_pairs needs variable_group (step 2+, still commented out in
# config.yaml) -- re-enable once that block comes back.
# locals {
#   project_env_pairs = merge([
#     for project_key, project in local.projects : {
#       for env in project.target_environments :
#       "${project_key}::${env}" => {
#         project_key = project_key
#         project     = project
#         environment = env
#         key_vault_name = replace(
#           trimprefix(project.variable_group.key_vault, "kv://"),
#           "{env}", lower(env)
#         )
#       }
#       if var.environment == "" || env == var.environment
#     }
#   ]...)
# }
