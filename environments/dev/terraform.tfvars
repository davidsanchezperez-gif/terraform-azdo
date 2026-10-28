# Var-file for the DEV environment layer.
#
# Usage:
#   terraform plan  -var-file=environments/dev/terraform.tfvars
#   terraform apply -var-file=environments/dev/terraform.tfvars

environment = "DEV"

azdo_org_service_url = "https://dev.azure.com/novobanco"
azdo_project_name    = "Fabric Workspaces"

# platform_subscription_id and azure_tenant_id are injected by env0 (TF_VAR_*).

config_file = "config/config.yaml"

shared_agent_pool_name                = "fabric-default-agent-pool"
# default_sonarqube_service_connection = "DDA-sqbe"

# service_principal_secrets is intentionally NOT set here -- it is
# only used for the (non-default) ServicePrincipal auth_scheme, and
# even then must be injected by the orchestrator via a TF_VAR_
# environment variable sourced from Key Vault, never committed here.
