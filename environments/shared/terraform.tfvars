# Var-file for the SHARED/BOOTSTRAP layer.
#
# Usage:
#   terraform plan  -var-file=environments/shared/terraform.tfvars
#   terraform apply -var-file=environments/shared/terraform.tfvars

environment = "" # shared/bootstrap layer -- see main.tf

azdo_org_service_url = "https://dev.azure.com/novobanco"
azdo_project_name    = "Fabric Workspaces"

# platform_subscription_id and azure_tenant_id are injected by env0 (TF_VAR_*).

config_file = "config/config.yaml"

shared_agent_pool_name                = "fabric-default-agent-pool"
# default_sonarqube_service_connection = "DDA-sqbe"
