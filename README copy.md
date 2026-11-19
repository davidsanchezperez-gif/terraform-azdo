# dda-iac-terraform-fabric

Terraform composition for the **SDG – Fabric Automation** project, based
on the "SDG - Fabric Automation" proposal (August 2026). This repository
implements the **SDG** side of the flow described in section 6B of the
proposal:

```
Development (SDG) → GitHub → Pull Request → DSI Review → env0 (plan/apply) → Azure DevOps + Microsoft Fabric
```

SDG owns this code; **it does not run Terraform locally against real
environments** — env0, governed by the DSI Platform team, is the only
deployment path (proposal sections I.3 / 6B).

## This repo does NOT create workspaces

Fabric workspaces are provisioned by DSI's own automation, triggered by an
ITSM request (proposal section I.2: "DSI Automatic Process"). **This
repository only ever looks up already-existing workspaces** (a
`data "fabric_workspace"` lookup by display name in `modules/workspace`) —
it never contains a `resource "fabric_workspace"`. DSI continues to own the
baseline CONTRIBUTOR group assignment; additional workspace role assignments
can be declared explicitly under the workspace artifact's `role_assignments`
in the selected YAML under `configs/`.

What SDG's Terraform *does* create/manage, inside those pre-existing
workspaces, are the artifacts declared in the selected YAML: lakehouses,
warehouses, notebooks, data pipelines, environments and deployment
pipelines.

## Integrated automation flow

The active Azure DevOps capabilities from `dda-iac-terraform-azdo` are now
composed locally in this repository; no sibling checkout or remote-state
access is needed. The AZDO baseline repository itself is unchanged.

| Step | Owner | Implementation / dependency |
|---|---|---|
| 1. Workspace, AZDO repository and Git integration | DSI | Existing workspace/repository lookups only; DSI must initialize the repository's default branch |
| 2. First commit: configs, devops and fabric folders; optional notebook source copies | AZDO provider | `module.azdo`: dedicated scaffold branch and `.tftpl` rendering; source copying to `code/notebooks/` defaults to enabled but is disabled for Platform DEV |
| 3. Pipelines, branch policies and authorizations | AZDO provider | After scaffolding: build/PR/release definitions, required build validation, reviewers, comment resolution, squash merge, shared approval environment and template repository authorization |
| 4. Lakehouses, data pipelines and Spark environments | Fabric provider | After AZDO bootstrap; lakehouses/warehouses precede environments and data pipelines |
| 5. Notebook creation and provisioning | Both providers | Fabric notebooks consume environment IDs; matching Git definitions under `fabric/*.Notebook/` contain resolved IDs |
| 6. Variable groups (final publishing phase) | AZDO provider | After all Fabric artifacts, deployment pipelines and notebook Git files; generated IDs/names, optional plain/Key Vault groups, shared group lookup and per-pipeline authorizations |
| 7. Build and publish wheels | Deferred by request | No wheel upload/build resource. `.whl` files in the text scaffold fail explicitly; build-template environment publication is disabled |
| 8. Deployment pipelines | Fabric provider | After the declared Fabric artifacts; completes before the final variable-group publishing phase |

These are real Terraform dependency edges, not just documentation. Artifact
`depends_on` references are validated against the supported order:
workspace -> lakehouse/warehouse -> environment -> data_pipeline -> notebook
-> deployment_pipeline. Unknown names, same-phase/forward edges and cycles
are rejected. Artifact names must be globally unique in a config.

The root preserves the existing Fabric module addresses and the empty
`environment` -> `DEV` default. A config without `azure_devops` remains
Fabric-only. The schema deliberately rejects artifact types without an
implementation instead of accepting and silently ignoring them.

### Single owner for shared AZDO resources

`azure_devops.management_environment: DEV` means **only the DEV state**
manages project-level AZDO resources. QUA/PRD states do not create copies.
Use one env0 environment/state for each deployment scope; never switch an
existing DEV state to QUA/PRD or change `management_environment` to transfer
ownership, since Terraform would plan to destroy the old state's resources.

The default configuration targets existing **DEV** workspaces. To deploy
another environment, provide a reviewed `config_path` with the correct
DSI-provisioned workspaces and artifact/stage definitions, and set the matching
`environment` input in its isolated env0 deployment. Environment selector
files are not used; deployment configuration lives under `configs/`.

### Platform Automation Processing: five isolated deployments

The new repository
`fabric-glb-platform-automation-processing` uses reviewed configs under
`configs/platform-automation-processing/`. The existing SDG configuration
is now `configs/data-points-model/dev.yaml`; its contents and state are
preserved. Create **five new env0 environments with
five independent states**, using the same Terraform source:

| env0 `environment` | env0 `config_path` | Existing workspace |
| --- | --- | --- |
| `DEV` | `./configs/platform-automation-processing/dev.yaml` | `GLB DEV PLATFORM AUTOMATION PROCESSING` |
| `FET` | `./configs/platform-automation-processing/fet.yaml` | `GLB FET PLATFORM AUTOMATION PROCESSING` |
| `INT` | `./configs/platform-automation-processing/int.yaml` | `GLB INT PLATFORM AUTOMATION PROCESSING` |
| `QUA` | `./configs/platform-automation-processing/qua.yaml` | `GLB QUA PLATFORM AUTOMATION PROCESSING` |
| `PRD` | `./configs/platform-automation-processing/prd.yaml` | `GLB PRD PLATFORM AUTOMATION PROCESSING` |

Set both Terraform variables explicitly. Each config declares only its target
environment so a mismatched environment fails the contract check. Do not
change `config_path` on the existing SDG deployment or switch environments
within one state. Paths to notebook sources and scaffold directories are
relative to the Terraform root, not to the YAML file.

Each scope provisions one lakehouse in `GLB <ENV> PLATFORM AUTOMATION`,
and one notebook plus its Spark environment in
`GLB <ENV> PLATFORM AUTOMATION PROCESSING`. Both workspaces are DSI-created
lookups; no Fabric data pipelines are created.
DEV additionally looks up all ten workspaces to assign the shared pipeline
stages, but does not manage the other states' lakehouses or notebooks.
No `_2` fallback copies are declared in the new project. Existing SDG
resources and its original configuration remain unchanged.
The existing sample notebook source is reused as a Spark/library smoke test,
not a newly implemented Processing ingestion workload. No Fabric data pipelines
or primary data-pipeline variable aliases are declared for these workspaces.
Wheels/library provisioning remains deferred.

Only `dev.yaml` declares AZDO management. It references the supplied repository
in the existing Fabric Workspaces project, creates `feature/fet-1` from
existing `main`, imports existing `develop`, uploads the scaffold, preserves
existing develop policies, and creates
three **paused** pipelines and the
generated `fabric-glb-platform-automation-processing-deployment` variable group.
Only `develop` is imported; DSI retains ownership of `main`. README is excluded to
preserve any initialized content. Use serial Git operations (`-parallelism=1`)
for the first env0 apply and check any pre-existing files/resources before apply.

The group references only `fabric-common-deployment` plus the new generated
group: no SDG-specific test group or `_2` values are copied. Group values are
published last and contain DEV artifacts, the ten workspace lookups and both
shared deployment pipelines/stages only when enabled. With Fabric deployment
pipelines disabled, their variables are omitted. The four Fabric-only configs
do not write repositories, Git files, policies, pipelines or variable groups;
their resource outputs remain available in their own states.
Aggregating FET/INT/QUA/PRD artifact IDs into the DEV group is **not implemented**.
Per-resource environment-prefixed inventory keys use the owner state's `dev`
prefix; workspace names and pipeline stage mappings, not that prefix, identify
the other environments. No other-state artifact IDs are fabricated.

The existing project, agent pool, Sonar connection, template repository and
approval Environment are reused. DSI owns **all shared-resource pipeline
authorizations**, including the template repository; these management flags
are disabled. Terraform only grants access to its new generated variable group.
DSI must validate shared group inputs, project-specific Sonar settings, the
DEV Key Vault URL and runtime permissions before enabling any pipeline.
Workspace provisioning and Git integration remain DSI-owned, not created here.

Platform DEV has `deployment_pipelines_enabled: false`. The obsolete v2
artifact definitions and production pipeline binding have been removed from
YAML. Fixed Terraform retirement addresses preserve any existing v2 pipelines
and their role assignments without relying on those definitions.
FET/INT/QUA/PRD configs declare no deployment pipelines.
Both the old unsuffixed and v2 pipelines and their role assignments are released from state
without destruction through the retirement module. They remain in Fabric,
unmanaged. Enabled pipelines use `module.managed_deployment_pipeline` and
`prevent_destroy`; disabled Platform exports no deployment pipeline variables.
The rest of the Fabric artifacts, paused AZDO pipelines and variable groups
remain enabled. Review an adoption/import plan before re-enabling existing
pipelines; flipping the flag alone is not safe.
No workspace assignments on old pipelines are changed automatically. Verify
the target workspaces are available and the caller has the required Admin
roles before apply. New names do not resolve missing permissions or API errors.
See the root README for migration and plan-review requirements.

As a controlled exception, Platform DEV now declares an isolated
`deployment_pipeline_creation_test`: a new `pl_platform_processing_empty_test` with
two private stages, DEV and QUA, without workspaces. Initial creation
succeeded without additional roles; the optional `admins` list now contains
two confirmed Users, each receiving Admin through an identity-keyed role
assignment. The original singleton assignment is migrated without recreation;
the pipeline and workspace permissions remain unchanged. Production artifacts
also support `admins`; legacy `principal` configurations remain compatible.
It does not enable the v2 pipelines, deploy content or activate
AZDO pipelines. Its ID is exposed in a separate test output, not the
production variable group. Existing pipelines are retained. The test uses a
distinct name because Fabric rejected the already-used `pl_platform_processing`
name. See the root README for the test plan and cleanup rules.

All ten workspaces use the same AZDO repository. `git_integration` on workspace
artifacts is metadata only and is exposed by `workspace_git_mapping`:

| Environment | DSI Git branch (both workspace families) |
| --- | --- |
| FET | `feature/fet-1` |
| INT | `develop` |
| DEV | `main` |
| QUA | Not specified (`null`) |
| PRD | Not specified (`null`) |

This is not automatic Git provisioning, synchronization or proof of a live
connection. DSI must define distinct Git folders/content boundaries for the
Lakehouse and Processing workspaces sharing a branch. No folder mapping was
provided, so Terraform does not guess it. Scaffold sources still land in the
unprotected FET branch for review/merge; `management.notebook_files: false`
prevents DEV-resolved notebook IDs being committed to that FET branch.
DEV main and INT develop receive code through the reviewed PR flow.

Creating stages does not execute promotions or configure the external release
templates to select both pipelines. Keep AZDO pipelines paused until those
inputs, cross-workspace lakehouse access and DSI Git folders are reviewed.
Coordinate promotions with Terraform ownership: do not run two writers against
the same Fabric artifacts. Library provisioning remains deferred.

`tests/platform-processing.tftest.hcl` exercises all five configs with mocked
providers, rejects a config/environment mismatch and repeats the DEV plan.
It does not verify live workspace access, SPN permissions, library availability
or the contents of the initialized main branch.

### Recreate AZDO resources safely

The agreed rollout is recreation, not state migration:

1. Disable the old AZDO-only env0 deployment/trigger before manually
   deleting its Terraform-managed resources. Never apply both repositories
   against the same AZDO objects.
2. **Preserve** the existing Git branches and the DSI-owned project,
   initialized repository, workspace, Git integration, service connections,
   shared variable groups and shared approval environment. This code does
   not recreate any of those.
3. Keep the existing Fabric state. Review its plan: existing Fabric items
   should not be recreated simply because AZDO support was added.
4. If a managed file, pipeline or group still exists,
   import it into its new address rather than deleting shared code or
   enabling blind overwrites. New file resources use
   `overwrite_on_create = false`. List existing managed branches under
   `repository.existing_branches` for declarative import; other managed
   branches are created from the configured default branch.
5. In env0, initialize the updated providers, select the reviewed YAML using
   `config_path`, set the matching `environment` input, and review a plan with
   `-parallelism=1`. Apply only through
   the DSI-governed env0 approval path. Serial Git writes avoid competing
   commits to the same branch during bootstrap.

### Pipeline activation and prerequisites

All three canonical pipelines start with `queue_status: paused` and
`skip_first_run = true`. Bootstrap creates/configures them but **does not
run a build or release**. The old duplicate `-ci`, `-pr`, `-cd` demo
definitions are not recreated.

DSI must grant the automation identity permissions only for the resource
categories Terraform manages. Shared approval environments require
Administrator-level authorization rights only when opting into management
of their pipeline permissions; the sample leaves this to DSI. No failing
authorization is caught or silently treated as success. The sample leaves
existing `develop` policies and branch ACLs to DSI.
The default branch must already exist in the initialized repository.

### Configurable AZDO ownership

`azure_devops.management` in the selected YAML controls each category independently.
These are **Terraform ownership controls**, not runtime enable/disable switches.
The checked-in values preserve the last successful deployment and keep the
three pipelines paused:

| Key | Sample | Meaning when true |
| --- | --- | --- |
| `branches` | `true` | Manage nondefault branches; adopt entries in `repository.existing_branches` |
| `scaffold_files` | `true` | Upload scaffold files, notebook source copies and CODEOWNERS, respecting exclusions |
| `notebook_files` | `true` | Upload generated Fabric notebook Git definitions after provisioning |
| `pipelines` | `true` | Manage pipeline definitions; false resolves existing definitions by name |
| `branch_policies` | `false` | Manage configured policies, but never on a branch in `existing_branches` |
| `branch_permissions` | `false` | Manage the configured contributor branch ACL, also respecting `existing_branches` |
| `variable_groups` | `true` | Manage declared groups and the generated Fabric group; false looks them up by name |
| `variable_group_authorizations` | `true` | Manage access to declared/generated groups, independently of group creation |
| `shared_variable_group_authorizations` | `false` | Explicit opt-in to authorize referenced shared groups |
| `template_repository_authorizations` | `true` | Manage pipeline access to the shared template repository |
| `environment_authorizations` | `false` | Allow per-pipeline `authorize_approval: true` to manage Environment access |
| `additional_authorizations` | `true` | Manage explicitly declared endpoint/queue/repository grants (the sample map is empty) |

Omitted keys default to true, except `shared_variable_group_authorizations`
which defaults to false. Environment access requires **both** its category
flag and the per-pipeline flag. Disabling scaffold/branch management assumes
the required files/branches already exist; there is no remote existence probe
or automatic create-or-adopt operation. Existing pipeline/group lookups must
succeed and do not prove runtime authorization. These controls do not disable
Fabric artifact provisioning.

**Safe handoff of resources already in state:** all managed AZDO resource
blocks retain their existing addresses and now have `prevent_destroy = true`.
Changing a flag to false, removing a managed map entry, or a replacement that
would delete a managed resource fails the plan rather than deleting it or
revoking access. This protection works only while the resource blocks remain
in the configuration: do not remove the whole module or resource blocks as
a way to disable them.

For an existing managed category, DSI must first explicitly detach **only**
the affected resource addresses from the correct DEV env0 state, through an
approved state operation (for example `terraform state rm`), then apply with
the category disabled. Review `terraform state list`, take a state backup
under DSI's secure handling process, and select exact instance addresses.
State can contain secrets; never commit or share the backup.
Do not detach a whole module or unrelated Fabric resources.

Address prefixes to select (inside `module.azdo["project"]` unless noted):

- Branches: `azuredevops_git_repository_branch.project`.
- Scaffold: `azuredevops_git_repository_file.scaffold`.
- Pipelines: `azuredevops_build_definition.this`.
- Policies: the five `azuredevops_branch_policy_*.managed` resource sets.
- Contributor ACL: `azuredevops_git_permissions.managed`.
- Template, Environment and additional access:
  `azuredevops_pipeline_authorization.templates`, `.managed_approval`, `.additional`.
- Root notebook files: `azuredevops_git_repository_file.notebook`.
- Variable groups: `module.azdo_variable_groups["project"].azuredevops_variable_group.this`.
- Variable-group access: `module.azdo_variable_groups["project"].azuredevops_pipeline_authorization.managed`;
  select declared or shared group instances according to the flag being disabled.

Re-enabling management of existing resources requires explicit adoption/import
where supported, not blind creation. Branch imports are already driven by
`existing_branches`; policies on those branches intentionally remain excluded.
Authorization create operations may write even if access is already granted.
Do not infer that a failed authorization means it already existed, or that a
failed lookup means the group was absent: permissions can cause both errors.

No automatic handoff, deletion, import of other categories, or pipeline run is
introduced by these flags. To verify the next deployment is truly a no-op,
run a real plan in the **same DEV env0 state** with the same provider lock and
inputs. Expect `0 to add, 0 to change, 0 to destroy` (no pending state handoff
or import). If anything differs, inspect the plan before applying; local
mock tests cannot guarantee absence of remote drift.
Branches are managed by native `azuredevops_git_repository_branch` resources
with Azure DevOps provider **1.16.0**, which supports branch import.
There is no Python branch script, local-exec provisioner, Azure CLI login,
token exchange or separate credential requirement. The provider uses the
authentication env0 already supplies.

Before the first adoption, list pre-existing managed branches in
`azure_devops.repository.existing_branches`. The checked-in list contains
`feature/fet-1` and `develop`, as confirmed for this repository. Root-level
`import` blocks adopt them using `<repository-id>:<short-branch-name>`.
All configured scaffold/policy/pipeline-source branches except the
DSI-owned default branch are always declared as resources. Unlisted
branches not already in state are created from `default_branch`.
Imports are idempotent once the target resource is in state.

The provider has no branch-list data source, so **this is explicit adoption,
not automatic discovery**. If an existing branch is omitted before adoption,
creation fails; add it to the list and re-plan. If a listed branch does not
exist, import fails; remove it from the list to let Terraform create it.
If an imported branch is later deleted outside Terraform, remove its import
entry before recreating it; otherwise Terraform attempts to import it again.
Keep `existing_branches` entries after adoption: this list also marks
pre-existing branches whose policies and branch ACLs must remain outside
Terraform ownership. Removing the policy branch from this list enables
policy management and may collide with existing policies.

Files and policies depend on native branch resources. Imported branches
keep their commits: `ref_branch` is creation-only and ignored after adoption.
`prevent_destroy = true` blocks branch deletion/replacement while these
resource blocks remain configured. Removing the whole module/resource
configuration also removes that protection; review ownership changes.
Compatibility `removed` blocks forget the old scaffold/policy resource
addresses without deleting refs. Removing the obsolete
`terraform_data.branches` marker has no remote effect or destroy command.

Review the first env0 plan: the two existing branches should be imported,
not recreated, and no Git branches should be destroyed. The provider and
lock file have been updated together so ordinary `terraform init` can
install the required version without a separate `-upgrade` setting.
Terraform **1.12.2+** matches the existing env0 runtime and supports the
isolated test-state syntax checked during configuration loading.

### Preserve existing repository content and policies

The sample scaffold uses `exclude_paths: [README.md]` to preserve the
implementation repository's existing README instead of uploading the
generic scaffold README. Exclusions match exact rendered output paths
(so `README.md` also excludes `README.md.tftpl`). Other managed files
retain `overwrite_on_create = false`; collisions still fail explicitly.
Do not exclude files already managed in state without reviewing the plan:
removing a managed file from the resource set normally plans its deletion.

When `branch_policy.branch` is listed in `repository.existing_branches`,
this module does not create, import or update any branch policies or
branch ACLs for that branch. Existing protections remain owned by their
current administrator. In the checked-in config, this applies to `develop`.
Policy settings in YAML are used only for policy branches not marked as
pre-existing; the pipeline name and branch still configure pipeline triggers.

Compatibility `removed` blocks release the former policy/ACL resource
addresses with `destroy = false`. Thus policies registered by a partial
apply are preserved rather than deleted. The plan may show that Terraform
will no longer manage them; it must not show their destruction.
If an older state owns policies on a branch not listed in
`existing_branches`, add that branch before applying this transition to
avoid attempting duplicate policies at the new resource addresses.
For a new policy branch, Terraform continues to create and manage policies
and optional contributor ACLs. Once Terraform creates that branch, do not
add it to `existing_branches`: doing so changes policy ownership.

### DSI-owned Environment pipeline authorization

The sample has `management.environment_authorizations: false` and release
`authorize_approval: false`: Terraform
neither looks up the approval Environment nor manages pipeline access to it
when no pipeline requests authorization. DSI must verify or grant access
for the exact release pipeline in `fabric-approval-glb` before activation.
This setting is not evidence that access is already authorized. Environment
approvals and checks remain unchanged; disabling Terraform authorization
does not bypass them.

The former `azuredevops_pipeline_authorization.approval` address is released
with `destroy = false` to avoid revoking any existing authorization during
handoff. Configurations intentionally enabling the management category and
using `authorize_approval: true`
manage authorization at `managed_approval` and still require appropriate
Environment permissions.

The scaffold reuses the established `fabric-global-cicd` templates.
Confirm the template repository/ref, agent pool, SonarQube service
connection, Key Vault URL and all referenced variable groups before applying.
Optional `additional_authorizations` grants selected pipelines access to
existing endpoint/queue/repository IDs without creating those resources.

`fabric_bindings` explicitly selects the primary workspace, lakehouse,
environment and deployment pipeline when multiple artifacts exist.
Its optional `data_pipeline` selects the primary data pipeline in the same
workspace; the sample uses `dp_data_points_ingest`.

The generated repo-specific group is published **last**, after all Fabric
modules (including deployment pipelines and their role assignments) and
notebook Git files. Deployment pipelines no longer depend on variable groups:
this reversal is necessary to export their IDs without a dependency cycle.
The group and its Terraform resource address are unchanged; this enhancement
intentionally updates its variables on the next apply, not shared groups.

Generated non-secret variables include:

| Family | Examples |
| --- | --- |
| Primary resource aliases, using the current lowercase environment prefix | `devWorkspaceId`, `devWorkspaceName`, `devLakehouseId`, `devlakehouseName`, `devLakehouseWorkspaceId`, `devLakehouseWorkspaceName` |
| Primary Spark environment and deployment pipeline | `devEnvironmentId`, `devEnvironmentName`, `devEnvironmentWorkspaceId`, `devEnvironmentWorkspaceName`, `devDeploymentPipelineId`, `devDeploymentPipelineName` |
| Primary data pipeline, when bound | `LakehousePipelineName`, `devLakehousePipelineId`, `devLakehousePipelineName`, `devDataPipelineId`, `devDataPipelineName`, `devDataPipelineWorkspaceId`, `devDataPipelineWorkspaceName` |
| Every artifact, including secondary resources | `<type>_<normalized-name>_id`, `_name`; scoped resources also have `_workspace_id` and `_workspace_name` |
| Every artifact with environment prefix | `devLakehouse_lh_data_points_model_2Id`, `devDataPipeline_dp_data_points_ingest_2Name`, `devNotebook_nb_data_points_ingest_2WorkspaceId`; types include Workspace, Lakehouse, Warehouse, Environment, DataPipeline, Notebook, DeploymentPipeline |
| Notebook Spark bindings | `notebook_<name>_environment_id`, `_environment_name`, `devNotebook_<name>EnvironmentId`, `devNotebook_<name>EnvironmentName` |
| Available workspace capacities | `workspace_<name>_capacity_id`, `devWorkspace_<name>CapacityId` (omitted when unassigned) |
| Deployment stages (1-based index) | `deployment_pipeline_<name>_stage_1_id`, `_name`, `_is_public`, `devDeploymentPipeline_<name>Stage1Id`, `Stage1Name`; workspace ID/name only for assigned stages |
| AZDO pipeline identities | `azdo_pipeline_<name>_id`, `_name`, `devAzdoPipeline_<name>Id`, `devAzdoPipeline_<name>Name` |
| Known AZDO configuration | `azdoProjectId`, `azdoRepositoryId`, `azdoRepositoryName`, `azdoDefaultBranch`, `azdoScaffoldBranch`, `agentPoolName`, `approvalEnvironmentName`, `buildPipelineName`, `sonarServiceConnectionName`, `keyVaultUrl`, `templateProjectName`, `templateRepositoryName`, `templateRepositoryRef` |
| Project and compatibility aliases | `project_name`, `projectName`, `projectLayer`, `environment`, `lakehouseName`, `environmentName`, `pipelineName` |

`LakehousePipelineName` is the **data pipeline** name; the existing
`pipelineName` remains the **deployment pipeline** name. The casing of
`devlakehouseName` is retained from the original template/example; do not add
`devLakehouseName` as a second variable because AZDO ignores name casing.
Invalid artifact/pipeline normalization collisions and duplicate variable
names ignoring case are rejected explicitly.

Characters other than letters, digits and underscores in per-resource names
become underscores. Only resources belonging to the current state are used.
DEV does not fabricate FET/INT/QUA/PRD IDs or infer stage-to-environment
mappings. Non-owner states expose their values through the
`fabric_variable_group_variables` Terraform output but do not write the
project-level group. No secret values, credentials or runtime build variables
are copied. Actual Sonar project keys/names remain shared-group inputs rather
than guesses based on this project's name.

Inspect `fabric_variable_group_variables`, `warehouse_ids`, `data_pipeline_ids`,
`deployment_pipeline_ids` and `deployment_pipeline_stages` in Terraform
outputs to see the resolved values. A subsequent unchanged apply should be
stable after the initial variable-group update.

The shared groups remain responsible for the other template inputs
(Fabric endpoint, Sonar project settings, validation workspace and
promotion-stage mappings, etc.). The sample deployment pipeline currently
declares Development/Test only; **do not enable the release pipeline until
the actual DEV/QUA/PRD stages, target workspaces and template inputs have
been reviewed**. Creating a pipeline definition is not verification of the
external template or its cloud deployment.

After bootstrap, enable the PR/build definitions through config, review and
merge scaffold changes via PR. Set `repository.scaffold.pipelines_branch`
to `main` only after the YAML has landed there. Keep the Terraform-managed
scaffold branch while its managed files remain in state.

Terraform remains the writer for declared items in its target workspace.
The build template's Git sync and notebook-reference mutation are disabled
to avoid a competing writer; Spark library publication is disabled while
step 7 is deferred. Do not enable a shared release Git sync against the same
Terraform-owned workspace without an explicit ownership/handoff design.

### Optional variable groups

The sample references and creates
`fabric-common-glb-automation-sdg-deployment_2` instead of looking up
`fabric-common-glb-automation-sdg-deployment`. The replacement contains only
the AZDO baseline test values `environment: DEV` and `hello: world`; it is
not a clone of the inaccessible group's actual contents. Keep pipelines
paused until DSI confirms the variables required by the shared templates.
The original group is not edited or deleted. `fabric-common-deployment`
remains an existing shared group and must be readable by the Terraform SPN.

By default Terraform authorizes pipelines only for declared/generated variable
groups (including the generated Fabric group and the test `_2` group).
The sample keeps referenced shared groups as read-only lookups: DSI owns their pipeline
authorizations and must verify access for the three exact pipeline IDs
before activation. Reading a group does not prove pipeline runtime access.
For `fabric-common-deployment`, check Library -> group -> Pipeline permissions.

The former `azuredevops_pipeline_authorization.this` addresses are released
using `destroy = false`, preserving any grants from partial deployments.
Owned-group grants are managed at the new `managed` addresses; shared-group
grants are no longer written or revoked with the sample flags. Review the transition plan for
state handoff, not deletion of existing authorizations.

`azure_devops.variable_groups` accepts non-secret `variables`, or a
`key_vault` object containing a vault name, existing service connection ID
and `secret_names`. The provider does **not** allow plain variables and
Key Vault linkage in the same group; declare separate groups.

Only secret **names**, never values, belong in this configuration. Groups
are not open to every pipeline (`allow_access = false`); access is granted
to the configured pipeline IDs individually. Names referenced by templates
but not declared here are looked up as existing DSI-owned groups.
Key Vault/OIDC failures remain subject to the upstream provider's
limitations and DSI's service-connection/network permissions.

## Structure

```
dda-iac-terraform-fabric/
├── configs/                 # Only deployment configuration source; one YAML per scope
├── config.schema.json       # Shared JSON Schema validating deployment YAMLs
├── versions.tf              # Terraform and provider versions
├── backend.tf                # Remote backend (placeholders — injected by env0)
├── providers.tf              # Fabric + Azure DevOps, credentials supplied by env0
├── variables.tf              # Root module input variables
├── locals.tf                  # Loads and normalizes the YAML selected by config_path
├── main.tf                    # Root module: instantiates modules per artifact type
├── azdo.tf                    # Notebook Git definitions and Fabric-backed variable groups
├── validation.tf              # References and phase dependency preconditions
├── outputs.tf
├── modules/
│   ├── azdo/                 # Existing repo, scaffolding, pipelines, policies, authorizations
│   ├── azdo_variable_groups/ # Plain/Key Vault groups and scoped pipeline access
│   ├── workspace/             # Looks up existing workspace; manages declared role assignments
│   ├── lakehouse/             # fabric_lakehouse (prevent_destroy)
│   ├── warehouse/             # fabric_warehouse (prevent_destroy)
│   ├── notebook/              # fabric_notebook
│   ├── data_pipeline/         # fabric_data_pipeline
│   ├── environment/           # fabric_environment and Spark settings
│   └── deployment_pipeline/   # fabric_deployment_pipeline
├── implementation_repositories/ # Parameterized AZDO scaffold, no binary wheels
├── tests/                    # Mocked provider tests: no cloud APIs or real apply
└── docs/
    └── PENDING_DECISIONS.md
```

## How it works

Each deployment is described by one YAML under `configs/`, selected by
`config_path` (default: `./configs/platform-automation-processing/dev.yaml`; schema in
`config.schema.json`, contract described in section 8 of the proposal):
project identification, layer (`layer`), target environments, owners, the
list of artifacts (type + name + which workspace they belong to), and
environment-specific parameters.

With no env0 input variables, the default is Platform Processing DEV.
Existing SDG deployments must explicitly select
`./configs/data-points-model/dev.yaml` before using this revision. Do not apply
the new default to an SDG state. Inspect any partial SDG creation in a new
Platform state before approving its next plan.

`locals.tf` loads that file with `yamldecode()` and `main.tf` instantiates
the corresponding module for each declared artifact, grouped by type. For
`type: workspace` entries, `name` must be the **display name of a
workspace DSI has already provisioned** — the module looks it up, it does
not create it. Every other artifact type (`lakehouse`, `warehouse`,
`notebook`, `data_pipeline`, `environment`) references that looked-up
workspace's ID via its `workspace` field.

## Naming convention

`<LAYER><ENV><PROJECT>` is the general naming prefix used elsewhere in the
proposal (section 6, policy-as-code). It's computed automatically in
`locals.tf` (`local.naming_prefix`) and exposed as an output — informational
for now, since no resource in this repo currently derives its name from it
(workspace naming is owned by DSI's provisioning, per the point above).

## Before running `terraform init` / `plan`

This is a **starting point**, not a production-ready module. Before using
it for real:

1. **Providers are pinned** to Fabric `1.14.0` and Azure DevOps `1.16.0`
   (required for native branch import). Commit the generated
   dependency lock file and re-check schemas before upgrading either.
2. **`backend.tf` intentionally declares no backend block.** env0 manages
   the real remote backend on its own (section 3, item
   `[TO CONFIRM: env0 remote state vs. Azure Storage]`); Terraform falls
   back to local state, so `terraform init` doesn't prompt for
   `resource_group_name` / `storage_account_name` / `container_name`.
3. **Do not run `terraform apply` manually against DEV/QUA/PRD.** The only
   deployment path is PR → DSI review → env0 (section 6B). This repo
   should only be used locally for `terraform fmt`, `validate` and a
   check `plan` (section 6C.1: SDG has visibility into plan/logs in
   DEV/QUA, but does not execute or approve production).
4. **Make sure the selected YAML's workspace `name` values are exact matches**
   of workspace display names DSI has already provisioned. If a name
   doesn't match, the `data "fabric_workspace"` lookup in `modules/workspace`
   fails to find it (`plan`/`apply` error), rather than silently creating
   anything — this repo has no fallback to create a missing workspace, by
   design.
5. Review `docs/PENDING_DECISIONS.md`: it collects every point marked
   `[TO CONFIRM]` in the original proposal that affects this code.

## Artifacts not yet covered by this scaffold

Semantic models, reports, connections and shortcuts (proposal section 1)
don't have a module yet. Add them following the same pattern as
`modules/lakehouse` when the project needs them.

## Validation without cloud access

Run these checks locally (or in a CI mechanism approved by DSI; workflow
files under `.github/workflows/` are restricted by repository rules). They
validate the YAML contract, Terraform formatting, provider schemas and
mocked-provider tests, and never perform a real plan/apply against Azure or
Fabric.

Use **Terraform 1.14+ for the test suite**: earlier versions cannot clean up
mocked resources with `prevent_destroy`. This test-runner requirement
is separate from the deployment minimum of Terraform 1.12.2. Each test scenario
uses isolated state so testing QUA or a different branch configuration does
not plan deletion of branches created by another scenario.

```text
python -m pip install -r requirements-validation.txt
check-jsonschema --schemafile config.schema.json configs/data-points-model/dev.yaml
terraform fmt -check -recursive
terraform init -backend=false -input=false
terraform validate
terraform test
```

`terraform test` uses mocked Fabric/AZDO providers even for test runs named
`apply`; they exercise only simulated resources and temporary test state.
Coverage includes integrated DEV, AZDO ownership filtering, DEV defaults,
legacy Fabric-only configs, invalid/cyclic dependencies, Key Vault groups,
rejected mixed-mode groups, mandatory reviewers, endpoint authorization,
configurable branch triggers, native branch declarations/import selection,
default-branch exclusion, invalid adoption entries, template/plain-file precedence,
disabled ownership categories, pipeline/group lookups, shared-group authorization
opt-in, independent group/access management and root read-only AZDO wiring.
Variable export coverage checks 139 resolved sample variables with assigned
capacity, primary and secondary resources, deployment stages, warehouse
metadata, omitted unassigned capacity and rejection of case-insensitive
duplicate names.
Repeated-plan scenarios also cover the transition from implicit management
defaults to the explicit sample controls and a second integrated DEV plan;
inspect their verbose plans for `No changes`.
Mocked tests do not prove the real provider's remote import behavior;
review the first authenticated env0 plan before applying.
The Spark source is provisioned, not executed by these tests; notebook
runtime/library availability must be verified separately in Fabric.
