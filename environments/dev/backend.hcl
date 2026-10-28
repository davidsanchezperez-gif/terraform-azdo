# Backend config for the DEV environment layer (service connection,
# Key Vault-linked variable group, AZDO Environment).
#
# Usage:
#   terraform init -backend-config=environments/dev/backend.hcl
#
# [TO CONFIRM with DSI Platform] concrete storage account details.
resource_group_name  = "TO-CONFIRM-rg-dsi-platform-tfstate"
storage_account_name = "TO-CONFIRM-tfstate"
container_name        = "tfstate"
key                    = "dda-iac-terraform-azdo/dev.tfstate"
use_oidc               = true
