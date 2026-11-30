# Remote backend (proposal section 3). Platform uses its FET state for all
# five environments; other configurations retain their own states.
# SDG NEVER runs the real apply — env0 orchestrates the real
# backend and injects/manages its own backend configuration outside this
# repo, so no backend block is declared here (avoids requiring
# resource_group_name/storage_account_name/container_name/key locally).
#
# [TO CONFIRM] env0's native backend vs. a directly managed Azure Storage
# Account (section 3).
