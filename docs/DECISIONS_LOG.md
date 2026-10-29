# Decisions log

Same convention as `SDG_Fabric_Automation.pdf` §10 "Decisions to close
before implementation": every open point is listed with its current
status, so nothing silently becomes an assumption. Items **D-01**
through **D-10** are new, introduced while building this repository.
Items carried over from the source PDF keep their original numbering
(prefixed `PDF-#`) and status.

## New items introduced in this repository

| # | Decision | Current proposal | Status |
|---|---|---|---|
| D-01 | Orchestrator for this repo's own Terraform | A DSI-operated orchestrator (env0, per the governing document), not an Azure DevOps Pipeline (see `docs/ARCHITECTURE.md` "Orchestration") | **Closed** — required by the prevailing DSI document |
| D-02 | CD mechanism for provisioned projects | Modern multi-stage YAML pipelines with `environment:` approval checks, replacing the DDA deck's classic `azuredevops_release_definition` | Proposed — functionally equivalent, current best practice; confirm no org policy mandates classic Release pipelines |
| D-03 | State isolation granularity | Two layers (shared + per-environment) instead of strict per-(project,environment) states | Proposed — trade-off documented in `README.md` "Two composition layers, four states"; revisit once project count grows |
| D-04 | Repository CI/CD engine for the *generated* projects | Native Azure DevOps YAML pipelines (the artifacts this repo creates run natively in AZDO — only *this* repo's own apply goes through DSI's orchestrator) | Closed |
| D-05 | Backend storage account / resource group | No backend block in `backend.tf`; env0 injects backend config and credentials (same pattern as dda-iac-terraform-fabric) | **[TO CONFIRM with DSI Platform]** — env0 native backend vs. directly managed Azure Storage |
| D-06 | AZDO org URL, project name, tenant ID, subscription ID | Placeholders in every `environments/*/terraform.tfvars` | **[TO CONFIRM with DSI Platform]** — blocks any apply until supplied |
| D-07 | No `hashicorp/azurerm` provider / no direct Azure subscription access | Removed the `azurerm` provider, its `provider` block and the `data.azurerm_key_vault` lookup entirely (previously in `versions.tf`/`providers.tf`/`data.tf`). The Key Vault a variable group links to is passed as a plain name string, resolved by Azure DevOps itself at pipeline runtime — Terraform never queries Azure directly. See `docs/ARCHITECTURE.md` §"Single-provider, no Azure subscription access". | **Closed** — SDG has no Azure account access on this program; Azure-side access stays exclusively with DSI Platform |
| D-08 | Orchestrator-specific configuration in this repo | Removed `env0.yml` entirely. This repo has zero orchestrator config: no environment/project mapping, no deploy triggers, no drift-detection schedule. It exposes only the generic Terraform inputs an orchestrator needs (`-var-file`/`-backend-config` per layer under `environments/`) and assumes nothing about which orchestrator DSI runs. | **Closed** — this repo targets GitHub only; env0 setup and any other orchestrator wiring is entirely DSI's responsibility |
| D-09 | WorkloadIdentityFederation (OIDC) service connection linked to a Key Vault variable group | `modules/service_connection` defaults `auth_scheme` to `WorkloadIdentityFederation` and `modules/variable_group` links to Key Vault via that connection's id. The upstream provider has an open issue (`microsoft/terraform-provider-azuredevops#1069`) where `azuredevops_variable_group` creation can fail against an OIDC-authenticated service connection ("Failed to generate an OIDC token for service principal"). Documented as a risk note in `modules/variable_group/main.tf`; the workaround if it reproduces is a PAT/SPN-secret-authenticated service connection for that environment's variable-group linkage specifically. | **Superseded by D-12** — no service connection or Key Vault variable group is provisioned here any more. (Originally: retest against the pinned provider version (`versions.tf`, `microsoft/azuredevops = 1.1.0`) during the first real `terraform apply`; flip to the PAT workaround only if it still reproduces) |
| D-10 | Format of `config.yaml`'s `environments.<ENV>.approvers` | `azuredevops_check_approval.approvers` (`modules/environment`) requires real Azure DevOps/Azure AD identity descriptors or object IDs — a plain email address is not resolved as an approver by the AZDO API. `config/schema/config.schema.json` and `config/examples/config.yaml` now say this explicitly and use an illustrative descriptor placeholder instead of a bare email. | **Superseded by D-11** — approvers are no longer set from this repo; the shared Environments carry their own approver groups |
| D-11 | AZDO Environments (approver groups) | Environments are **shared approver groups** (e.g. `fabric-approval-csp`, `-cspie`, `-csp-customer`, `-fcc`, global), already existing and managed outside this repo; one group serves many repositories. `modules/environment` only *references* the existing Environment (`data.azuredevops_environment`) and authorizes the repo's release pipeline on it (`azuredevops_pipeline_authorization`); it creates no Environment and attaches no approval check. 1:1 environment-per-repository was rejected (more complex to manage when approvers change). Default group for a new repo is configurable; the finer mapping (regex on the naming convention, or a request) comes later. Creating/maintaining the groups themselves belongs to a separate project. | **Closed** — decided in the 2026-10-27 demo. Supersedes D-10 for this repo (no approvers are set here). Needs the SPN to be allowed to read the Environment and authorize pipelines on it **[TO CONFIRM]** |
| D-12 | Service connection and Key Vault variable groups | DSI already creates the Fabric/Azure DevOps service connection and the common variable groups when it creates the repository and workspace, so provisioning them here would duplicate them. `modules/service_connection` and `modules/variable_group` are no longer part of the roadmap. The pipelines only *reference* the variable groups by name (`scaffold.parameters.variable_groups`). | **Closed** — decided in the 2026-10-27 demo |

## Carried over from SDG_Fabric_Automation.pdf §10 (relevant to this repo)

| PDF # | Decision | Status per source document | Relevance here |
|---|---|---|---|
| PDF-1 | Official repository and orchestration system | Closed — GitHub + a DSI-operated orchestrator (env0); AZDO restricted to provisioning | Adopted as-is (`docs/ARCHITECTURE.md`); the orchestrator itself is out of this repo's scope (D-08) |
| PDF-2 | List of supported artifacts and operations | Proposed, to validate with SDG | This repo's artifact list (repository, branch policies, pipelines, variable groups, service connections, environments) should be re-confirmed against the final version |
| PDF-3 | Permission matrix per identity and environment | Closed | Encoded in `modules/service_connection` (OIDC-first, one SPN per environment) and `modules/repository` permissions |
| PDF-4 | Source of truth and reconciliation | Closed | Drift detection is a scheduled, read-only `terraform plan`, configured on DSI's orchestrator (D-08) — nothing to set up in this repo |
| PDF-5 | State, drift, rollback and deletion strategy | Proposed — close backend and retentions | Directly blocks D-05/D-06 above |
| PDF-6 | Approval and operation RACI | Proposed — name approvers | Blocks populating `environments.PRD.approvers` in `config/examples/config.yaml` with real identities |
| PDF-9 | Code quality/security tooling | Closed, thresholds pending from DSI Platform | `scripts/policy_checks.py` and the CI YAML's SonarQube stage are wired for it; concrete quality-gate thresholds still need to come from DSI |
| PDF-10.1 | Acceptance criteria and service metrics | Open | Not yet instrumented in this repo; candidate for a future `docs/METRICS.md` once orchestrator run history is available |

## What SDG needs from DSI to unblock this repo

Mirrors the source PDF's own "PART III Summary for SDG" §4:

1. Confirmed `dda-iac-terraform-azdo` GitHub repository access for the
   developers who will work on it.
2. Backend storage account details (D-05).
3. AZDO org URL, project name, tenant ID, platform subscription ID
   (D-06) — DSI supplies these as plain identifiers; SDG does not
   need Azure subscription access to use them (D-07).
4. Per-environment SPN client IDs (or confirmation that OIDC/workload
   identity federation is fully available, in which case client IDs
   are still needed but no secret ever is).
5. Named PRD approvers (PDF-6).
6. Orchestrator wiring (env0 or whatever DSI operates) against this
   GitHub repository and its `environments/*` layers — entirely DSI's
   setup; this repo has nothing further to provide for it (D-01, D-08).
