# Backend config for the QUA environment layer.
# Usage: terraform init -backend-config=environments/qua/backend.hcl
resource_group_name  = "TO-CONFIRM-rg-dsi-platform-tfstate"
storage_account_name = "TO-CONFIRM-tfstate"
container_name        = "tfstate"
key                    = "dda-iac-terraform-azdo/qua.tfstate"
use_oidc               = true
