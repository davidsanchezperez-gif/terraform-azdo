# Backend config for the SHARED/BOOTSTRAP layer (repository, branch
# policies, CI/CD pipeline definitions -- environment-agnostic
# artifacts, one Git repo serves every branch/environment).
#
# Usage:
#   terraform init -backend-config=environments/shared/backend.hcl
#
# [TO CONFIRM with DSI Platform] concrete storage account details.
resource_group_name  = "TO-CONFIRM-rg-dsi-platform-tfstate"
storage_account_name = "TO-CONFIRM-tfstate"
container_name        = "tfstate"
key                    = "dda-iac-terraform-azdo/shared.tfstate"
use_oidc               = true
