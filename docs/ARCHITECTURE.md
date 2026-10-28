# Architecture

## End-to-end flow this repository participates in

```
ITSM request (self-service form)
        │
        ▼
DSI Automatic Process  ── creates Azure foundations (Key Vault, network,
        │                  private endpoints), Fabric workspaces, and the
        │                  AZDO project itself
        ▼
DDA Automatic Process  ── translates the approved ticket into config.yaml,
        │                  opens the commit + PR on GitHub
        ▼
GitHub PR (this repo)  ── branch protection, mandatory reviewers, CI checks
        │                  (schema validation, terraform fmt/validate,
        │                  SonarQube, policy-as-code, plan review)
        ▼
Merge to main
        │
        ▼
DSI orchestrator        ── terraform apply, under the DSI-managed SPN
        │                  (OIDC-first); PRD requires a named-approver gate.
        │                  Selecting/operating this orchestrator (env0, per
        │                  the governing document) is entirely DSI's setup,
        │                  outside this repository.
        ▼
Azure DevOps            ── repository + branch policies + CI/CD pipelines +
  (provisioning target)    variable group + service connection + environments
        │                  created/updated for the onboarded project
        ▼
Callback → ITSM ticket updated & closed (owned by DSI, out of this repo's scope)
```

This repository owns exactly one segment of that chain: turning
`config.yaml` into the Azure DevOps artifacts a project needs. Everything
upstream (ITSM, Fabric foundations) and downstream (Fabric workspace
Fabric-item provisioning) is owned by the other two repositories /
DSI's own automation.

## Terraform resource mapping

| AZDO concept | Terraform resource | Module |
|---|---|---|
| Repository + starter scaffolding | `azuredevops_git_repository`, `azuredevops_git_repository_file` | `modules/repository` |
| Min-reviewers / no self-approval | `azuredevops_branch_policy_min_reviewers` | `modules/repository` |
| Comment resolution required | `azuredevops_branch_policy_comment_resolution` | `modules/repository` |
| Squash merge only | `azuredevops_branch_policy_merge_types` | `modules/repository` |
| Block direct push / force-push / bypass | `azuredevops_git_permissions` | `modules/repository` |
| CI build (schema/fmt/validate/SonarQube/policy/plan) | `azuredevops_build_definition` | `modules/pipeline` |
| CI is a mandatory PR check | `azuredevops_branch_policy_build_validation` | `modules/pipeline` |
| CD / promotion pipeline | `azuredevops_build_definition` | `modules/pipeline` |
| Per-environment identity | `azuredevops_serviceendpoint_azurerm` | `modules/service_connection` |
| Key Vault-linked variables | `azuredevops_variable_group` | `modules/variable_group` |
| Deployment target + approval gate | `azuredevops_environment`, `azuredevops_check_approval` | `modules/environment` |
| Existing AZDO project (read-only) | `data.azuredevops_project` | `data.tf` |
| Shared agent pool (read-only) | `data.azuredevops_agent_queue` | `data.tf` |

## Single-provider, no Azure subscription access

This repository declares exactly one provider (`versions.tf`):
`microsoft/azuredevops`. There is no `hashicorp/azurerm` provider
anywhere in this repo, and no direct Azure subscription access is
required to plan or apply it — deliberately, since SDG has no Azure
account access on this program. Everything Azure-side (Key Vaults,
networking, identities, the AZDO project itself) is DSI Platform's
responsibility (§I.3 "DSI owns the how and the where").

Two places that mention Azure only ever pass plain metadata strings
into Azure DevOps API objects, never touch Azure directly, and were
previously (incorrectly) implemented against `hashicorp/azurerm` —
corrected in this revision:

- `modules/service_connection` creates an
  `azuredevops_serviceendpoint_azurerm` object — an *Azure DevOps*
  resource (part of the `azuredevops` provider) whose *type* happens
  to be "AzureRM". Its `azurerm_subscription_id`/`azurerm_spn_tenantid`
  attributes are DSI-supplied strings stamped onto that AZDO object;
  Terraform never authenticates against the subscription they name.
- `modules/variable_group` links an `azuredevops_variable_group` to a
  Key Vault by *name* only (`key_vault { name = ... }`). Azure DevOps
  resolves that name via the linked service connection at pipeline
  runtime — Terraform never looks the vault up itself, so no
  `data.azurerm_key_vault` lookup (or any other azurerm data source)
  exists in this repo.

## config.yaml contract (field reference)

See `config/schema/config.schema.json` for the enforceable version.
Summary, per project entry:

| Field | Purpose |
|---|---|
| `display_name`, `layer`, `technical_owner`, `business_owner`, `itsm_ticket` | Project identification (§8 "mandatory fields") |
| `target_environments` | Which of FET/INT/LAB/DEV/QUA/PRD this project uses |
| `repository.*` | Repo name, default branch, starter folders |
| `branch_policy.*` | Reviewer count, CODEOWNERS, merge/push restrictions |
| `pipeline.ci.*` / `pipeline.cd.*` | Pipeline YAML paths, agent pool, SonarQube connection |
| `variable_group.key_vault` | `kv://` reference — **never** a literal secret |
| `variable_group.secrets` | Secret *names* exposed to pipelines (values stay in Key Vault) |
| `service_connection.*` | Auth scheme (OIDC-first), per-environment SPN client id |
| `environments.<ENV>.approvers` / `.min_approvers` | Named-approver gate (populate for PRD) |
| `cross_workspace_links` | Declared, bilateral links to the Fabric-side config.yaml |

## State isolation strategy

The source document's precedence hierarchy is: **GitHub repo (desired
state) > Terraform state (applied state) > actual AZDO configuration >
CMDB (inventory) > ITSM request (trigger)**. Any divergence between
state and reality is drift, caught by a scheduled, read-only
`terraform plan` (§2 "Periodic drift detection"). Scheduling that job
is configured on DSI's orchestrator, not in this repository — there is
nothing here for SDG to set up for it.

This repo splits state along the boundary that actually has different
lifecycles: project-level artifacts (repository, policies, CI/CD
*definitions*) don't change per environment, so isolating them
per-environment would only add avoidable plan/apply overhead; the
service connection / variable group / environment gate genuinely do
differ per environment and are isolated accordingly. See
`docs/DECISIONS_LOG.md` **D-05** for the trade-off against the
source document's strictest per-(project,environment) reading.

## Orchestration: why no Azure DevOps Pipeline runs `terraform apply` here

The DDA decks' TO-BE diagram shows an Azure DevOps Pipeline running
`terraform plan`/`apply`. The DSI document supersedes that: a
DSI-operated orchestrator (env0, per the governing document) is the
only component that executes Terraform, for every IaC repository in
this program, including this one. Running this repo's own apply from
an Azure DevOps Pipeline would mean the tool doubles as both the
resource it manages and the thing managing it — awkward to bootstrap
(the pipeline that deploys AZDO pipelines needs an AZDO pipeline to
exist first) and inconsistent with the single-orchestrator model DSI
requires for auditability.

This repository deliberately contains **no orchestrator-specific
configuration** (no `env0.yml` or equivalent, no CI/CD wiring that
calls `terraform apply`): selecting, hosting and configuring whatever
runs Terraform against this GitHub repo is entirely DSI Platform's
responsibility. `docs/DECISIONS_LOG.md` **D-01** records this as the
primary DDA/DSI reconciliation point, and **D-08** records the
follow-up decision to keep this repo orchestrator-agnostic.
