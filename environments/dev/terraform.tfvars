# Var-file for the DEV environment layer.
#
# Usage:
#   terraform plan  -var-file=environments/dev/terraform.tfvars
#   terraform apply -var-file=environments/dev/terraform.tfvars

environment = "DEV"

azdo_org_service_url = "https://dev.azure.com/novobanco"
azdo_project_name    = "Fabric Workspaces"

config_file = "config/config.yaml"

shared_agent_pool_name                = "fabric-default-agent-pool"
# default_sonarqube_service_connection = "DDA-sqbe"
