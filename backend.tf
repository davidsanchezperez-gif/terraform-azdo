############################################################
# backend.tf
#
# Remote state: one state per project and per environment (see
# docs/ARCHITECTURE.md "State isolation strategy"). env0 orchestrates
# the real backend and injects/manages its own backend configuration
# and credentials outside this repo, so no backend block is declared
# here (avoids requiring resource_group_name/storage_account_name/
# container_name/key locally for `terraform init`).
#
# [TO CONFIRM] env0's native backend vs. a directly managed Azure
# Storage Account (see docs/DECISIONS_LOG.md D-05).
############################################################

# No backend block: env0 injects the backend config and credentials.
