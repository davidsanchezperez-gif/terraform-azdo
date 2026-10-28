# Naming conventions

Computed once, in `modules/naming`, and reused everywhere so a
convention change is a one-module edit.

## Pattern

```
<layer>-<project>[-<environment>]
```

- `layer`: program/domain code from `config.yaml` (`dda`, `dsi`,
  `shared`), lower-kebab-cased.
- `project`: the project key from `config.yaml` (`enr_refdata` →
  `enr-refdata`).
- `environment`: lowercased FET/INT/LAB/DEV/QUA/PRD; omitted for
  environment-agnostic artifacts (repository, CI/CD definitions).

Examples:

| Artifact | Name |
|---|---|
| Repository | value of `config.yaml`'s `repository.name` (free-form, e.g. `enr-refdata`) |
| Service connection | `dda-enr-refdata-dev-sc` |
| Variable group | `<repository.name>-vg`, e.g. `enr-refdata-vg` (one per environment; environment is implicit in which state created it) |
| AZDO Environment | `dda-enr-refdata-dev`, `dda-enr-refdata-qua`, `dda-enr-refdata-prd` |

## Cross-reference with the Fabric-side RBAC convention

The Fabric side uses `GAZDTFAB_<LAYER><ENV><PROJECT>_CONTRIBUTOR` for
its workspace-contributor groups (`SDG_Fabric_Automation.pdf` §5).
`modules/naming` also exposes a `contributor_group_style_id` output
in that same shape (e.g. `GAZDTFAB_DDADEVENR_REFDATA`) purely so an
auditor can visually correlate an AZDO artifact with its Fabric-side
counterpart when reviewing evidence across both repositories — this
repo does not create or manage that group itself (identity/group
management is DSI/IAM-owned).

## Tags / metadata

Every module that creates a taggable-equivalent AZDO object (where the
provider exposes one — description fields, mostly, since native AZDO
objects have limited tagging support compared to Azure resources)
receives the `modules/naming` `tags` output:

```hcl
{
  "managed-by"        = "terraform"
  "source-repository"  = "dda-iac-terraform-azdo"
  "schema-version"      = "<config.yaml schema_version>"
  "layer"                = "dda"
  "project"              = "enr-refdata"
  "environment"          = "dev" # or "shared"
}
```
