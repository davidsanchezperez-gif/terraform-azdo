# Automation flow gap tracking

Review date: **November 17, 2026**.

Project: **Platform Automation Processing**.
Baseline: the shared "Automation flow" diagram, steps 1 through 8, and the
[Platform FET configuration](../configs/platform-automation-processing/fet.yaml).

This document tracks functional gaps in the flow. The review is based on
code and configuration; it does not certify the current state of Azure DevOps,
Fabric or env0. Tests using mocked providers do not replace a real execution.
Do not mark a gap as closed without recording supporting evidence.

## Confirmed decisions

- DSI remains responsible for workspaces, the repository and Git integration,
  as well as shared resources and their permissions.
- The project owner confirmed that DSI creates the Git connection and branch
  names in this repository must remain metadata. Terraform is not expected to
  create, synchronize or verify that connection; G01 is closed on this basis.
- Per-file scaffold commits are accepted. A single atomic initial commit is
  not required. Promotion uses reviewed PRs, not automatic Terraform merges;
  the procedure below does not authorize pipeline activation or cloud deployment.
- Platform FET no longer publishes notebook source copies into `code/`.
  The existing copy is retained in Azure DevOps and released from Terraform
  state without deletion. Notebook creation in Fabric remains enabled.
- **2026-11-30 (supersedes the 2026-11-17 build decision):** step 6 consumes
  the **pre-built wheels** maintained by the platform team in
  `GLB_PRD_LH_ManagementEnvironment/Files/To_install` (workspace
  "GLB PRD Management Environment"): all six `.whl` files plus
  `PublicLibraries/environment.yml`. No wheel is built in this repo or in
  AZDO, and nothing is published to a feed.
- Installation and Spark Environment publication run **in FET only**
  (`GLB_FET_ENV_PlatformProcessingSpark`) through
  `scripts/environment_libraries_sync.py`, invoked by Terraform
  (`modules/environment`, `terraform_data.library_sync`) when env0 sets
  `TF_VAR_environment_library_sync_enabled=true`. Other environments receive
  libraries through promotion, not through this script.
- `sparksettings.json` in the same folder is **not applied** yet:
  `fabric_spark_environment_settings` already owns Spark settings
  [TO CONFIRM content and owner with Ana].
- Step 7, Fabric deployment pipelines, remains **disabled by decision**.
  Do not re-enable it as part of the wheel implementation.
- The diagnostic pipeline and Bash workspace probe are retired. Existing
  pipeline and role assignments are retained in Fabric and released from state.
- Platform declares no Data Pipelines by prior decision. Their absence is
  not an outstanding defect unless the scope is explicitly changed.

## Status by step

| Diagram step | Current code/configuration status | Tracking |
|---|---|---|
| 1. Create workspace, repository and Git integration | Confirmed as DSI-owned. Terraform looks up existing resources; branch names intentionally remain metadata. No Terraform connectivity gap. | G01 closed; separate DSI -> env0 hand-off remains open in G02 |
| 2. First commit, code and folders | Per-file scaffold commits accepted. Platform source copying into `code/` disabled; existing copy retained unmanaged. Manual PR procedure documented; final pipeline branch selection and real promotion validation remain pending. | G03 in progress |
| 3. Configure repository, pipelines and policies | Three AZDO pipelines provisioned in a paused state. Policies on the existing `develop` branch are neither managed nor verified. | G04, G05 |
| 4. Create Lakehouse, Data Pipelines and Environment | Lakehouse and Spark Environment implemented in separate workspaces. Data Pipelines are outside the current scope. | Real execution validation in G10 |
| 5. Create and provision notebooks | Direct creation in Fabric remains enabled from IaC source files. Both source copying into `code/` and Git definition publication are disabled for Platform. Existing source copy retained unmanaged. | G06 |
| 6. Build, publish and install wheels | Source confirmed (central OneLake store, no build). FET installation implemented with an idempotent script driven by Terraform; real env0 execution pending. | G09, G10 |
| 7. Create Fabric deployment pipelines | Production disabled; legacy and v2 pipelines retained without destruction. User confirmed isolated two-stage test creation; two Users now configured in an Admin list, pending apply. | D07 |
| 8. Create variable groups | Generated group and pipeline authorization implemented for FET; shared group reused. Other environments do not manage their own groups. | G05, G11 |

## Gap register

Owners for open gaps below are **proposed**, not confirmed assignments.
Statuses: **Pending**, **Blocked**, **In progress**, **Closed**.

| ID | Priority | Status | Outstanding action | Proposed owner / dependency | Closure criteria |
|---|---|---|---|---|---|
| G01 | High | Closed | No implementation action required. The project owner confirmed that DSI creates the Git connection and branch names must remain metadata. Connection and branch/folder handling, including QUA/PRD, remain outside this repository's ownership. | DSI (confirmed responsibility) | Closed by project-owner confirmation on 2026-11-17. No Terraform connection management or verification required; this closure does not claim an independent cloud connectivity test. |
| G02 | Medium | Pending | Complete automatic DSI -> env0 integration: actual payload, endpoint, authentication, adapter and project/environment mapping to an approved configuration/state. Only a draft JSON contract exists. | DSI + integration team | A test request triggers a plan in the correct environment/state without exposing credentials or bypassing apply approval. |
| G03 | Medium | In progress | Per-file commits accepted and PR procedure documented below. Agree on the final pipeline YAML/default branch configuration and validate an actual promotion from `feature/fet-1` through `develop` to `main`. No automatic merge implementation required. | Project team + DSI; activation requires G04/G05 | Accepted commit model and documented procedure completed. Close after branch configuration is approved and a real PR/merge demonstrates that the selected pipeline reads the intended YAML/code. |
| G04 | High | Pending | Check actual `develop` policies and agree on `main` policies. Code skips policies for existing branches; `CODEOWNERS` alone does not enforce mandatory approval, and no mandatory reviewer IDs are configured. | DSI / AZDO administrators | Evidence of required reviews, comment resolution, build validation and approvals. Ownership of each policy agreed without overwriting external controls. |
| G05 | High | Pending | Validate pipeline access to templates, the shared group, agent pool, service connections, Key Vault and approval Environment where applicable. Agree on template versions and required variables. | DSI / AZDO administrators | Authorized execution using the intended identity; no shared-resource permission assumed. Templates used by the DEV wheel flow do not require step 7 or its variables. |
| G06 | High | Pending | Define a single owner for notebook updates after bootstrap: Terraform or CI/CD/Git. Complete the path from an implementation-repository change to Fabric without concurrent writers. | Project team + DSI | A controlled notebook change reaches DEV through the agreed mechanism, with correct references and without being reverted by the next plan/sync. |
| G07 | High | Blocked | Confirm repository, branch/tag, paths, versions and dependencies for `dq_framework` and `functional_testing_framework`. Corporate templates are references, not proof that complete source code is available locally. Message prepared for Jennifer; delivery/reply not confirmed. | Library owners, coordinated with Jennifer/DSI | Accessible source locations and approved versions for both libraries, including packaging configuration and build/runtime requirements. |
| G08 | High | Pending | Implement reproducible builds and publish both wheels as a pipeline artifact, reusing applicable corporate template patterns without publishing to a feed. | Project team; depends on G07 | Build produces both wheels with expected names/versions and publishes them with traceability to source code and execution. Build errors or missing wheels fail the pipeline. |
| G09 | High | Pending | Download the artifact from the selected execution, install the wheels in the existing DEV Spark Environment and publish changes. Define failure recovery and prevent concurrent installations. | Project team + DSI; depends on G05 and G08 | Exactly the wheels from that artifact are installed; publication completes successfully and errors/timeouts fail the pipeline. QUA/PRD remain unchanged and no Fabric deployment pipelines are used. |
| G10 | High | Pending | Validate the actual DEV flow: remaining provisioning, build, artifact, installation, publication and test notebook execution. Also verify current notebook dependencies, including `great_expectations`; the Environment module does not guarantee its installation. | Project team + DSI; wheel validation depends on G09 | Successful real execution, expected imports/versions in a new Spark session, no unexpected destruction or hidden errors. Evidence and recovery procedure recorded. |
| G11 | Medium | Pending | Agree on how DEV/INT/QUA/PRD variables will be published/consumed. FET manages AZDO; looking up ten workspaces does not generate complete groups for each environment. | Project team + DSI | Approved design without cross-environment ID mixing, or explicit exclusion while the group remains FET only. |

## Step 2 - Accepted commit model and PR procedure

### Commit model

Terraform publishes scaffold files to `feature/fet-1` using separate commits.
This is accepted behavior, not a gap requiring a single-commit implementation.
Platform FET disables notebook source copying via
`azure_devops.management.notebook_sources: false`. The existing
`code/notebooks/nb_platform_processing_ingest.py` file is retained remotely,
but a state-retirement migration stops Terraform managing or recreating it.
This does not delete `code/` from the implementation repository.

Review the complete branch diff after the env0 apply finishes successfully.
A failed apply can leave only some file commits present; resolve the failure
and verify the full expected content before opening or completing the PR.
Do not treat an individual successful commit as a completed bootstrap.

### Bootstrap promotion

1. **Prepare the branch.** Confirm the intended Platform repository and
   `feature/fet-1` source branch. Check that the completed bootstrap contains
   the expected `devops/`, `fabric/` and configuration files. New notebook
   source copies under `code/` are not expected for Platform.
   The `fabric/` folder does not imply that Git notebook definitions are
   enabled; their publication remains disabled for Platform.
2. **Open the first PR in Azure DevOps.** Use source `feature/fet-1` and
   target `develop`. Include the bootstrap scope, related env0 execution,
   expected files and any known exclusions in the description. Review the
   entire diff for unrelated files, secrets and incorrect environment IDs.
3. **Review and validate.** Obtain the approvals required by the agreed
   repository policies, resolve comments and complete required checks.
   G04/G05 must establish the actual policies, permissions and safe validation
   pipeline configuration. If required validation cannot run because a
   pipeline is paused or unauthorized, resolve that prerequisite with DSI;
   do not bypass the policy or enable all pipelines to complete the PR.
4. **Merge to develop.** Complete the PR using the merge strategy allowed by
   the approved policy. Do not select automatic deletion of `feature/fet-1`:
   it remains Terraform-managed, is the current pipeline branch, and is
   declared as FET Git metadata. Deletion or repurposing needs a separate
   ownership and dependency review.
5. **Promote to main.** After validating the `develop` content, open a second
   PR from `develop` to `main`. Review the full diff, including any unrelated
   changes already on `develop`, and obtain the required IT/DSI approvals
   before completion. Do not push directly or merge automatically from Terraform.
6. **Record evidence.** Add both PR links, merge commit IDs, validation results
   and the approved pipeline branch configuration to the evidence table below.
   A merge alone is not evidence that Fabric has been updated.

### Pipeline branch selection and activation

Currently `repository.scaffold.pipelines_branch` is not set, so pipeline
definitions fall back to `feature/fet-1`. Merging files into `develop` or
`main` does **not** change that setting.

Before activation, agree on the final YAML/default branch behavior for the
build, PR validation and release pipelines. Review any necessary change in
the IaC configuration; do not make an untracked UI edit that Terraform would
later revert. Confirm the selected branch contains all expected YAML files.
Validate the actual branch/commit used by each pipeline type, including PR
validation and release completion triggers, rather than assuming they all
use the same source.

The three existing AZDO pipelines remain paused until their policies,
permissions, templates and scope are approved under G04/G05. Promotion is not
permission to trigger a release, synchronize a Fabric workspace or apply
Terraform. DSI owns Git integration; notebook update ownership remains G06.
Fabric deployment pipelines remain disabled, including the former diagnostic test.

### Subsequent changes

For Terraform-generated scaffold files, update their authoritative inputs in
the IaC repository through its reviewed PR and env0 process, then review and
promote the resulting implementation-repository changes using the PR procedure
above. Platform notebooks still use sources in the IaC repository; the old
unmanaged `code/` copy is not an update channel to Fabric. Do not edit the same
managed content independently in both repositories. The long-term notebook
change mechanism still requires the ownership decision in G06.

## D07 - Controlled exclusion: Fabric deployment pipelines

- Current configuration: `deployment_pipelines_enabled: false` in Platform FET.
- Legacy and v2 pipelines must leave Terraform state **without being deleted
  from Fabric**; their variables are not exported to the generated group.
- Operational verification pending: review the actual env0 plan/apply and
  record that these pipelines were not created, updated, replaced or destroyed.
- Do not confuse these with Azure DevOps CI/CD pipelines: the latter are
  required for step 6 and are currently paused.
- Re-enabling Fabric deployment pipelines requires a separate decision and a
  reviewed adoption/import plan. Changing the flag alone is not a safe
  reactivation procedure.
- The diagnostic pipeline and its Admin assignments are retired from state
  using `destroy = false`. They remain in Fabric, with any existing workspace
  associations unchanged. The Bash probe is removed; remove its old env0
  variable if set. Review the next plan for no deletes or replacements.
- Obsolete v2 artifact definitions and the production pipeline binding have
  been removed from Platform FET YAML. Fixed retirement addresses remain in
  Terraform to preserve existing pipelines during upgrades. No diagnostic
  pipeline is configured.

## Agreed wheel implementation sequence (revised 2026-11-30)

1. **G07 (closed):** source is `Files/To_install` in
   `GLB_PRD_LH_ManagementEnvironment` (workspace `11f9dc9f-…`, lakehouse
   `2c967405-…`), declared in `fet.yaml` -> `artifacts[environment].libraries`.
2. **G08 (not applicable):** no build; the platform team publishes the wheels.
3. **G09 (implemented, not executed):** `scripts/environment_libraries_sync.py`
   lists the source, uploads missing wheels, prunes staged wheels no longer
   in the source, imports `environment.yml` only if it changed, and publishes
   only when needed. Offline tests: `tests/python/`.
4. **G05 / G10:** before enabling the flag in env0, confirm that the
   deployment SPN can **read** the PRD management lakehouse (OneLake, scope
   `storage.azure.com`) and **write** the FET Environment, that `python3` is
   available on the runner, and how the provider authenticates (client
   secret vs OIDC). Then validate imports in a new Spark session.

Re-sync after the platform team drops new wheels: bump
`libraries.revision` in `fet.yaml` (Terraform only re-runs the script when
the Environment, the `libraries` block or the script change). Step 7 stays
disabled.

## Evidence and closure

Add a row when updating a gap. Do not store tokens, passwords or payloads
containing secrets.

| Date | ID | Status change / outcome | Evidence (PR, execution, plan or test) | Validated by |
|---|---|---|---|---|
| 2026-11-17 | G01 | Closed: DSI creates the Git connection; branch names intentionally remain metadata. No Terraform connectivity implementation required. G02 remains open as a separate integration task. | Explicit user confirmation in this conversation; no independent cloud verification performed. | Project owner (user confirmation) |
| 2026-11-17 | D07 | Isolated test authorized: new `pl_platform_processing`, two empty stages, no workspace or additional role assignments. Production pipeline enablement unchanged. | User approved two empty stages; subsequent creation failed due to the name conflict recorded below. | Creation failed; no success claimed |
| 2026-11-17 | D07 | Fabric rejected the already-used name `pl_platform_processing`. Test configuration renamed to `pl_platform_processing_empty_test`; stages and existing pipelines unchanged. | Reported `InvalidInput`, request ID `31637fe7-fc39-4590-afd9-931b40e27584`. Renamed test still requires an env0 plan/apply. | Operational validation pending |
| 2026-11-17 | D07 | User confirmed creation succeeded. Next change grants the confirmed User principal pipeline Admin separately; stages remain empty and pipeline identity is preserved. | User success report and explicit principal confirmation in this conversation. Admin apply and workspace assignment tests remain pending. | Creation confirmed by user; Admin grant pending |
| 2026-11-17 | D07 | Admin configuration converted to a list containing two confirmed Users. Existing singleton grant migrates to its identity key; second grant is added. Shared module supports lists while retaining legacy singleton compatibility. | User requested the second principal and confirmed its User type. Actual env0 plan/apply remains pending. | Operational validation pending |
| 2026-11-19 | D07 | Diagnostic pipeline and Bash probe retired; Fabric deployment pipelines remain disabled. | User confirmed the Admin changes worked and requested deactivation. State retirement plan/apply remains pending. | Project owner; retirement not yet applied |
| 2026-11-17 | G03 | In progress: per-file commits accepted; manual PR procedure documented. Final pipeline branch configuration and real PR/merge validation remain pending. | Explicit user acceptance in this conversation and the Step 2 procedure above; no PR created or merged as part of this documentation change. | Commit model accepted by project owner; operational validation pending |
| 2026-11-17 | G03, G06 | Platform source copying into `code/` disabled by user decision; existing copy retained remotely through state retirement. Fabric notebook provisioning unchanged. | Mocked migration plan/apply and repeat plan passed without file destruction; real env0 apply pending. | Operational validation pending |
| 2026-11-17 | G07-G09 | Scope agreed: two frameworks, pipeline artifact, CI/CD installation in DEV only. Implementation not started; library sources missing. | User decision; technical execution evidence pending. | Pending |
| 2026-11-30 | G07-G10 | Scope changed: consume all pre-built wheels + environment.yml from `GLB_PRD_LH_ManagementEnvironment/Files/To_install`; install in FET only; no build (G08 n/a). Sync script and Terraform wiring implemented behind `environment_library_sync_enabled` (default false). | User decision; screenshots of the store shared by Ana; 14 offline pytest cases, `terraform validate` OK. No real execution. | Operational validation pending |

## References

- [Active Platform FET configuration](../configs/platform-automation-processing/fet.yaml).
- [AZDO scaffold, branches and pipelines](../modules/azdo/main.tf).
- [Policy management condition and resources](../modules/azdo/policies.tf).
- [Spark Environment creation](../modules/environment/main.tf).
- [Generated variables and notebook publication to Git](../azdo.tf).
- [CI/CD templates published in the scaffold](../implementation_repositories/devops).
- [JSON integration contract](../integration/dispatch-request.schema.json).
- [Deployment pipeline retirement guidance](../README.md).
- [Cross-cutting pending decisions](PENDING_DECISIONS.md).

Numbering follows the shared diagram: **wheels are step 6** and **deployment
pipelines are step 7**. Some historical code comments use different numbering.
