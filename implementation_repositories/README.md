# Fabric implementation repository

This scaffold is managed by `dda-iac-terraform-fabric`.
The sample configuration excludes this generic README from uploads to
preserve the implementation repository's existing README.

- `code/notebooks/`: optional initial notebook source copies, controlled by
  `azure_devops.management.notebook_sources` (default `true`). Platform DEV
  disables copying; its existing copy is retained unmanaged without deletion.
- `fabric/`: scaffold folder and, when `management.notebook_files` is enabled,
  notebook definitions with resolved workspace/environment IDs. Platform DEV
  disables these Git definitions; notebook provisioning in Fabric is unaffected.
- `configs/`: configuration consumed by the shared build/release templates.
- `devops/`: build, PR quality and release pipelines.

Workspaces, the repository, Git integration, service connections and shared
approval checks are provisioned by DSI. Terraform manages the declared
Fabric items; do not also deploy those items through an independent Git
sync or release process into the same workspace.

Wheel construction and publication are deferred and are not activated.
