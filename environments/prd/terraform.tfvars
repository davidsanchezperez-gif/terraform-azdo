# Var-file for the PRD environment layer.
# Extra care: PRD applies require the named orchestrator/deployment
# gate approval described in SDG_Fabric_Automation.pdf §6C.2, on top
# of everything DEV/QUA require.
#
# Usage:
#   terraform plan  -var-file=environments/prd/terraform.tfvars
#   terraform apply -var-file=environments/prd/terraform.tfvars   # gated

environment = "PRD"

azdo_org_service_url = "https://dev.azure.com/novobanco"
azdo_project_name    = "Fabric Workspaces"

# platform_subscription_id and azure_tenant_id are injected by env0 (TF_VAR_*).

config_file = "config/config.yaml"

shared_agent_pool_name                = "fabric-default-agent-pool"
# default_sonarqube_service_connection = "DDA-sqbe"
