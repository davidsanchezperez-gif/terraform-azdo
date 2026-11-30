# dda-iac-automation-fabric-lifecycle
DDA Fabric Lifecycle Ansible Automation Repository

## Configuration

### New Platform state and branch ownership

The temporary reset overrides have been removed. Platform treats `develop`
as externally owned: it is not imported, created, modified or deleted, and
its branch policies and permissions remain unmanaged. Scaffold files are
written only to `feature/fet-1`. The DSI-owned repository, `main`, workspaces
and shared resources remain outside Terraform ownership.
The normal `prevent_destroy` protections for managed Azure DevOps resources
are restored; a future full destroy may therefore be blocked.

Use the new, empty Platform state only after confirming that no other state
owns the same target resources and checking the actual remote inventory.
An empty state does not mean that Fabric items, Azure DevOps pipelines, variable
groups, `feature/fet-1` or scaffold files are absent. Existing objects require
an individually reviewed adoption or cleanup plan; Terraform cannot safely
create duplicates or overwrite existing scaffold files automatically.
Two INT Fabric workspaces are connected to `develop` by DSI. Terraform does
not manage their Git connections or commit to that branch, but external Git
synchronization or automation must be controlled separately.

Do not use the old Platform state for this fresh deployment. The compatibility
`removed` block for `retained_platform_develop` forgets that address only in
a normal apply, not a destroy plan. If an old state still tracks `develop` at
any address, stop and agree an authorized state handoff before operating on it.
Never approve a plan that imports, changes or deletes `develop`.

Deployment configuration lives only under [`configs/`](configs/). There is
no root `config.yaml`. `config_path` selects the entry-point YAML. Platform FET
explicitly loads the additional Fabric artifacts listed in that file; other
entry points do not deploy all files in the directory.

| Project / environment | `config_path` | `environment` |
| --- | --- | --- |
| Data Points Model DEV (explicit selection, existing SDG configuration) | `./configs/data-points-model/dev.yaml` | `DEV` |
| Platform Processing (all five environments; default) | `./configs/platform-automation-processing/fet.yaml` | `FET` |

Keep each project in its own state. Never change an existing deployment's
`config_path` to point to a different project or environment.
Without input variables, this repository now selects Platform Processing FET.
An empty `environment` selects the configured AZDO management environment,
or DEV when none is configured. If env0 already sets `environment=DEV` or
the former Platform `config_path`, update those inputs for the new FET state.
Do not switch an existing DEV-owned Platform state to FET: the artifact
addresses and variable-group bindings differ and need a reviewed migration.
Before using this revision in an existing SDG state, explicitly set
`config_path = "./configs/data-points-model/dev.yaml"` to preserve its scope.
If a new Platform state already attempted the old SDG default, inspect its state
and plan before applying; changing the default does not undo partial creation.
If env0 explicitly sets the former `./config.yaml` path, update it to
`./configs/data-points-model/dev.yaml` in the same SDG state. Only the file
location changed; resource declarations and Terraform addresses are preserved.

Source/scaffold paths inside each YAML remain relative to the Terraform root,
not the YAML directory. [`config.schema.json`](config.schema.json) is the
shared validation schema, not a second source of deployment values.
YAML files under `tests/fixtures/` are test inputs, not deployment configs.

### Provisioning Platform artifacts in every environment

Run the new Platform FET env0 deployment on this revision. The
`additional_fabric_environments` list in
[`fet.yaml`](configs/platform-automation-processing/fet.yaml) adds DEV, INT,
QUA and PRD to the same state.
The four environment YAMLs supply the Fabric item definitions; do not run
them as separate deployments alongside this configuration. If another state
already owns any target items, stop and arrange a reviewed state migration
or import before applying. Use Terraform 1.12.2 or newer and confirm that
the execution identity can manage items in all target workspaces.
For the first apply, configure the env0 environment variable
`TF_CLI_ARGS_apply=-parallelism=1` to serialize scaffold Git commits; remove
or adjust it after the bootstrap if appropriate. This does not require an
additional Terraform apply.

For each environment `<ENV>`, verify that the plan targets these items:

| Fabric item | Target workspace |
| --- | --- |
| `lh_platform_processing` (Lakehouse) | `GLB <ENV> PLATFORM AUTOMATION` |
| `envrt_platform_processing_spark` (Spark Environment) | `GLB <ENV> PLATFORM AUTOMATION PROCESSING` |
| `nb_platform_processing_ingest` (Notebook, linked to the Spark Environment above) | `GLB <ENV> PLATFORM AUTOMATION PROCESSING` |

For an empty state and empty target workspaces, expect five Lakehouses, five
Spark Environments, five notebooks and their Terraform-managed Spark settings,
plus the configured Azure DevOps resources. No Fabric Deployment Pipelines
or Data Pipelines are declared. Stop if the plan proposes importing, changing
or deleting `develop`, or replacing or deleting existing resources. After the approved apply, verify
`platform_additional_fabric_ids` and the items in Fabric. The root artifact
outputs and generated variable group describe FET; DEV IDs are under
`platform_additional_fabric_ids["DEV"]` and are not exported to the group.
Verify external template requirements before enabling the paused pipelines.
Removing an environment from the list later is
not a pause switch: review the resulting plan and state ownership first.

#### Optional Fabric Data Pipelines

Add a `data_pipeline` artifact to each environment YAML where it is needed.
For example, under `artifacts` in `fet.yaml`:

```yaml
- type: data_pipeline
  name: dp_platform_processing
  workspace: GLB FET PLATFORM AUTOMATION PROCESSING
```

In additional environments, use either declared workspace for that same
environment. Pipeline IDs appear in `data_pipeline_ids` for DEV and in
`platform_additional_fabric_ids` for FET, INT, QUA and PRD. No Data Pipelines
are declared in the active Platform configuration. The module provisions
the Fabric item only, without activities or schedules. This feature does not
enable Fabric Deployment Pipelines.

### Workspace capacity visibility

Workspace artifacts may set `skip_capacity_state_validation: true` when the
deployment identity can access workspaces but cannot list their assigned
capacities. Platform's five environment configs explicitly enable this Fabric
1.14.0 option; other configs retain capacity validation by default.
Workspace IDs, capacity assignments and role permissions are not changed.
This skips a provider check, not an authorization requirement for reading items.

Before every plan/apply with this option, independently verify both Platform
capacities are active and the workspaces' items are accessible. The provider
warns that inactive capacities can cause items to appear missing and be removed
from Terraform state, causing drift. Stop if a plan unexpectedly removes or
recreates existing artifacts. Restore the option to `false` once capacity
visibility is available.

### Fabric deployment pipeline protection

Deployment pipelines use `prevent_destroy`. A plan that would destroy or
replace a pipeline, including one marked tainted or whose stages require
replacement, fails while this protection is present. It does not repair
partially created pipelines or prevent destruction if the resource block is
removed from configuration. Investigate the remote pipeline and state, back up
state through the approved env0 process, and agree on a recovery plan before
changing or removing this protection.

Platform FET sets `deployment_pipelines_enabled: false` and declares no
production deployment pipeline artifacts or production pipeline binding.
The obsolete v2 definitions have been removed from YAML; their fixed
state-retirement addresses remain in Terraform so upgrading older states
still preserves those remote pipelines. The old
`module.deployment_pipeline` instances use a retirement module whose `removed`
blocks forget pipelines and role assignments with `destroy = false`. They
remain in Fabric, unmanaged; no workspaces are unassigned automatically.
The v2 `module.active_deployment_pipeline` instances now use the same retirement
module, releasing any partially created v2 pipelines and role assignments
without destruction, independently of YAML artifact declarations. All existing pipelines remain in Fabric; no workspaces
are unassigned. Deployment pipeline outputs are empty, and their ID/name/stage
variables (including `pipelineName`) are omitted from the generated group.
Lakehouse, Spark environment, notebook and the three paused Azure DevOps
pipelines remain enabled. Existing generated groups may update to remove the
deployment pipeline variables; review downstream template requirements.

Review the first plan for both pipeline generations and their roles being
forgotten **without destruction**, with no updates or replacements of those
pipelines. The diagnostic pipeline and its Admin assignments are also
released from Terraform state without deletion. No new Fabric pipeline is
expected. If an old
pipeline still owns a target workspace, or the execution identity lacks Admin
access on a workspace being assigned, creation can fail again. A new name does
not fix permissions or `UnknownError`. Do not retry failed creates blindly.
Do not re-enable the flag without a reviewed adoption/import plan for any
existing v2 pipelines; they are no longer tracked by this state.
This is a one-way retirement of the previous `active_deployment_pipeline`
addresses, not a general-purpose pause/resume switch. Disabling resources
already adopted at `managed_deployment_pipeline` addresses requires a new,
reviewed state-retirement migration before changing the flag.

The existing SDG pipeline `pl_data_points_model` moves to
`module.managed_deployment_pipeline` via chained `moved` blocks, without
recreation. Configs without the flag retain enabled behavior by default.
Other consumers with additional
pipeline names need their own reviewed address migration before upgrading.

### Retiring the diagnostic pipeline

The diagnostic pipeline, its Admin assignments and the Bash probe are no
longer configured. Native `removed` blocks release any diagnostic pipeline,
Admin role instances (including older addresses) and probe state without
destroying remote resources. Review the env0 plan for "will no longer be
managed" and `destroy = false`; do not approve pipeline or role deletion,
replacement or workspace unassignment. The pipeline, existing grants and any
workspace associations remain in Fabric unmanaged. Remove any obsolete
`fabric_dev_workspace_probe` env0 variable. Future cleanup or adoption
requires a separate reviewed decision.

Production `deployment_pipeline` artifacts also accept `admins`, a non-empty
list of `{ id, type }` principals. Use it instead of the legacy `principal`
field, not alongside it. The shared module keys list grants by type and
case-normalized Object ID and rejects duplicate identities. Existing
single-principal configurations remain supported, with their singleton
grant moved to `admin[0]` without recreation. Converting an existing
production singleton into an `admins` list needs its own reviewed state
migration/import to avoid recreating the same remote grant. This change
does not enable any production pipeline in Platform.

### Recovery of the accidental SDG branch state

The legacy module address `azuredevops_git_repository_branch.managed` is
released with `removed { lifecycle { destroy = false } }`. Azure DevOps keeps
those branches and commits; this state no longer owns them. The new
`azuredevops_git_repository_branch.project` address targets the selected
repository and retains `prevent_destroy`. This is intentionally not a `moved`
block: transferring the old state would still require repository replacement.

Platform FET declares `develop` in `repository.unmanaged_branches`, creates
`feature/fet-1` from `main`, and leaves `develop` and its policies untouched.
Unlike `existing_branches`, `unmanaged_branches` does not import the branch.
It must not overlap `existing_branches` or contain the scaffold branch.
Existing states need a separately reviewed handoff before changing ownership;
simply setting this field does not safely detach a branch already in state.

The older address change affects states consuming this module revision.
SDG's config imports both branches at the new address. Any other
consumer must list its existing branches in `repository.existing_branches`
before upgrading, otherwise creation of an existing branch will fail.

Platform Automation uses two existing workspaces per environment: Lakehouses
in `GLB <ENV> PLATFORM AUTOMATION`, notebooks/Spark in
`GLB <ENV> PLATFORM AUTOMATION PROCESSING`. FET looks up
all ten workspaces and loads the other environments into the same state.
The shared repository's DSI-owned Git mapping is FET=`feature/fet-1`,
INT=`develop`, DEV=`main`; QUA/PRD are unspecified. Workspace
`git_integration` is metadata, not managed connectivity. Resolved notebook Git
writes are disabled so resolved notebook IDs are not published to the scaffold branch.

Platform FET also sets `azure_devops.management.notebook_sources: false`:
new runs no longer copy notebook sources into `code/notebooks/` in the
implementation repository. Fabric notebooks still read their configured
sources from this IaC repository, and the remaining scaffold is unchanged.
Other configurations retain source copying by default.

The existing Platform file
`code/notebooks/nb_platform_processing_ingest.py` is moved to a retirement
module and forgotten with `destroy = false`. It stays in Azure DevOps,
unmodified and unmanaged; this change does not delete the existing `code`
folder. Review the first env0 plan for a forget-without-destruction action,
not a file delete or replacement. Retain the migration declarations for
states that have not yet upgraded. Re-enabling copying of that existing file,
or disabling source copying in other states, requires a reviewed state
adoption/retirement migration, not just changing the flag.

Validate a selected config before deployment, for example:

```text
check-jsonschema --schemafile config.schema.json configs/data-points-model/dev.yaml
terraform init -backend=false -input=false -lockfile=readonly
terraform validate
terraform test
```

See [the detailed operational guide](<README copy.md>) for ownership,
dependencies and pipeline activation prerequisites.

## Upstream automation hand-off (draft)

The initial logical JSON contract for dispatching a request to env0 is in
[`integration/dispatch-request.schema.json`](integration/dispatch-request.schema.json),
with a sample in
[`integration/dispatch-request.example.json`](integration/dispatch-request.example.json).
It identifies the upstream run, project, target environment, and requests a
**plan only**; env0 approval controls remain in force for any apply.

This is not yet an env0 REST API payload, and it deliberately carries no
`config_path`, workspace IDs, credentials, or resource outputs. The integration
adapter should resolve the project/environment to an approved env0 environment
and checked-in config. Endpoint/authentication details and any provisioning
outputs will be merged after DSI shares Jennifer's producer payload and the
API contract. Do not put secrets in this JSON.
