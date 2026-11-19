# dda-iac-automation-fabric-lifecycle
DDA Fabric Lifecycle Ansible Automation Repository

## Configuration

Deployment configuration lives only under [`configs/`](configs/). There is
no root `config.yaml`. Terraform loads exactly one YAML per deployment through
`config_path`; it does not merge or deploy all files in the directory.

| Project / environment | `config_path` | `environment` |
| --- | --- | --- |
| Data Points Model DEV (explicit selection, existing SDG configuration) | `./configs/data-points-model/dev.yaml` | `DEV` |
| Platform Processing DEV (default) | `./configs/platform-automation-processing/dev.yaml` | `DEV` |
| Platform Processing FET | `./configs/platform-automation-processing/fet.yaml` | `FET` |
| Platform Processing INT | `./configs/platform-automation-processing/int.yaml` | `INT` |
| Platform Processing QUA | `./configs/platform-automation-processing/qua.yaml` | `QUA` |
| Platform Processing PRD | `./configs/platform-automation-processing/prd.yaml` | `PRD` |

Set both Terraform variables in the corresponding env0 deployment. Each
project/environment requires an independent state. Never change an existing
deployment's `config_path` to point to a different project or environment.
Without input variables, this repository now selects Platform Processing DEV.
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

Platform DEV sets `deployment_pipelines_enabled: false` and declares no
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
pipelines. The isolated creation test described below is the only expected
new Fabric pipeline. If an old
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

### Isolated deployment pipeline creation test

Platform DEV declares `deployment_pipeline_creation_test` separately from
production pipeline artifacts. It creates a **new** `pl_platform_processing_empty_test`
at `fabric_deployment_pipeline.creation_test["processing"]`, with exactly two
private stages, **DEV** and **QUA**, and **no assigned workspaces**.
The initial creation succeeded without additional role assignments, as
reported by the project owner. The YAML now has an `admins` list containing
both confirmed User principals. Each receives pipeline **Admin** through a
separate `fabric_deployment_pipeline_role_assignment.creation_test_admin`
instance keyed by `User:<object-id>`. Reordering the list does not change
assignment identity. This does not change workspace permissions or execute
a deployment.
This tests pipeline creation without calling workspace assignment, the
operation that previously failed after creation.

Fabric rejected `pl_platform_processing` with `InvalidInput` because that name
is already in use. The test therefore uses a distinct name; it is not an
adoption of the existing pipeline. The old unsuffixed pipeline and both v2
pipelines remain unmanaged and untouched; this test does not import, update
or reuse their IDs. The new ID and stages are exposed only through
`deployment_pipeline_creation_test`, not through production pipeline outputs
or generated variable-group bindings. Azure DevOps pipelines remain paused.
`deployment_pipelines_enabled: false` still applies to production artifacts,
not this explicit test.

For the already-created pipeline, review the next env0 plan for the first
Admin assignment moving from the old `["processing"]` address to its
identity-based key without recreation, plus one new assignment for the
second user. If the first grant has not yet been applied, both grants will
be created. Neither the pipeline nor its two stages should change or be
replaced. Neither stage has a `workspace_id`. Initial creation
success confirms creation only, not workspace assignment or deployment
permissions; the Admin grant requires a separate successful apply.
Omitting `admins` on a fresh test creates no additional role assignment.
Removing a managed administrator later requires a reviewed permission/state
change; the role assignment is protected against destruction.
`prevent_destroy` protects the test resource; cleanup or adoption into a
production flow requires a reviewed state/ownership plan. Do not remove the
resource block to bypass protection.

#### One-off DEV workspace assignment probe

The opt-in `fabric_dev_workspace_probe` uses Bash, `curl`, and `jq` on the
env0 runner. It requires the same client-secret SPN as the Fabric provider
(`FABRIC_TENANT_ID`, `FABRIC_CLIENT_ID`, and `FABRIC_CLIENT_SECRET`, or their
`ARM_*` equivalents). It does not fall back to a CLI or personal identity.
Do not use it as written if the Fabric provider uses OIDC or another auth method.

On the existing Platform Processing DEV state, set `environment=DEV` and
`fabric_dev_workspace_probe=true`. Before approving, verify that the only
planned change is creation of `terraform_data.fabric_dev_workspace_probe[0]`
and its input IDs match the existing `pl_platform_processing_empty_test` and
`GLB DEV PLATFORM AUTOMATION PROCESSING`. The command runs during apply only.
It reads the DEV stage, refuses to overwrite an assignment, and sends
`assignWorkspace` only if the stage is empty. It logs HTTP status and Request ID
and reads the stage again to verify success. QUA is not touched.

Success leaves a real DEV association; it does not deploy content. Disable
the probe after the run. Reconcile the stage assignment with Terraform before
approving another normal apply. Do not remove `prevent_destroy` to bypass a
replacement plan. If the probe fails after the POST or times out, inspect
the stage before retrying; the request may already have succeeded.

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

Platform DEV imports its existing `develop` branch, creates `feature/fet-1`
from `main`, and leaves existing develop policies untouched. Review the
migration plan for **forget without destroy** at the legacy addresses, import
of Platform `develop`, and creation of Platform `feature/fet-1`. Do not approve
deletions/replacements of SDG resources. This recovery only releases branch
ownership, not other resources possibly registered by an earlier partial apply.
Retain a state backup through the approved env0 process.

This address change affects every state consuming this module revision.
SDG's config already imports both branches at the new address. Any other
consumer must list its existing branches in `repository.existing_branches`
before upgrading, otherwise creation of an existing branch will fail.

Platform Automation uses two existing workspaces per environment: Lakehouses
in `GLB <ENV> PLATFORM AUTOMATION`, notebooks/Spark in
`GLB <ENV> PLATFORM AUTOMATION PROCESSING`. DEV looks up
all ten workspaces; other states own only their local artifacts.
The shared repository's DSI-owned Git mapping is FET=`feature/fet-1`,
INT=`develop`, DEV=`main`; QUA/PRD are unspecified. Workspace
`git_integration` is metadata, not managed connectivity. Resolved notebook Git
writes are disabled so DEV IDs are not published to the FET scaffold branch.

Platform DEV also sets `azure_devops.management.notebook_sources: false`:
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
