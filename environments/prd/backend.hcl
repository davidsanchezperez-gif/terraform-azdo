# Backend config for the PRD environment layer.
# Usage: terraform init -backend-config=environments/prd/backend.hcl
resource_group_name  = "TO-CONFIRM-rg-dsi-platform-tfstate"
storage_account_name = "TO-CONFIRM-tfstate"
container_name        = "tfstate"
key                    = "dda-iac-terraform-azdo/prd.tfstate"
use_oidc               = true
