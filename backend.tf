# Remote backend (proposal section 3). One state per project and per
# environment; SDG NEVER runs the real apply — env0 orchestrates the real
# backend and injects/manages its own backend configuration outside this
# repo, so no backend block is declared here (avoids requiring
# resource_group_name/storage_account_name/container_name/key locally).
#
# [TO CONFIRM] env0's native backend vs. a directly managed Azure Storage
# Account (section 3).
