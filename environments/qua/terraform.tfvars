# Var-file for the QUA environment layer.
# Usage:
#   terraform plan  -var-file=environments/qua/terraform.tfvars
#   terraform apply -var-file=environments/qua/terraform.tfvars

environment = "QUA"

azdo_org_service_url = "https://dev.azure.com/novobanco"
azdo_project_name    = "Fabric Workspaces"

# platform_subscription_id and azure_tenant_id are injected by env0 (TF_VAR_*).

config_file = "config/config.yaml"

shared_agent_pool_name                = "fabric-default-agent-pool"
# default_sonarqube_service_connection = "DDA-sqbe"
