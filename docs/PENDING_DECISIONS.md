# Pending decisions affecting this code

Extracted from the "SDG - Fabric Automation" proposal (August 2026). Until
these are closed, this scaffold uses placeholder values.

For the current Platform flow, status, dependencies and closure criteria, see
[Automation flow gap tracking](AUTOMATION_FLOW_GAPS.md). Step numbering there
follows the shared diagram: wheels are step 6; Fabric deployment pipelines
are step 7 and remain disabled.

| Item | Where it affects this repo | Proposal section |
|---|---|---|
| DSI approval of the pinned providers (Fabric 1.14.0, AZDO 1.16.0 for native branch import); Terraform >= 1.12.2 (existing env0 runtime); mocked tests require >= 1.14 | `versions.tf`, `azdo_branches.tf` | 3. Terraform state |
| Remote backend: env0 vs. direct Azure Storage, real names | `backend.tf` | 3. Terraform state |
| Backend backup retention (`[X days]`) | — (DSI-managed) | 3. Terraform state |
| Exact display names of the pre-provisioned workspaces this project uses, matching what DSI's ITSM-triggered automation created | Selected `configs/` YAML -> `artifacts[type=workspace].name` | I.2 Provisioning architecture |
| Definition of `CDE` (acronym) | — | 0.2 Definition of acronyms |
| Concrete SonarQube quality gate thresholds | outside this repo (pipeline) | 6. Pipeline controls |
| Provisioning / incident SLAs | outside this repo | 7. Operating model |
| Minimum evidence retention (3 years or another policy) | outside this repo | 6C.10 Logging, audit and retention |
| Retirement of the old AZDO-only env0 deployment before recreation, while retaining DSI-owned repositories/workspaces/shared resources | `README.md`, `azure_devops.management_environment` | Integrated automation steps 1-3 |
| Confirm upstream JSON fields, env0 endpoint/API request shape, authentication, and how the adapter maps the target to an env0 environment; merge producer outputs with the draft contract | `integration/dispatch-request.schema.json`, `integration/dispatch-request.example.json` | Automation integration |
| Shared template version/inputs, stage mappings and activation of paused pipelines | Selected `configs/` YAML -> `azure_devops` | Integrated automation steps 3/8 |
| Administrator authorization on the shared approval environment, shared variable groups, template repository and service connections | `modules/azdo`, `modules/azdo_variable_groups` | Integrated automation steps 3/6 |
| Business owner, currently null in the sample contract | Selected `configs/` YAML -> `project.business_owner` | Project ownership |
| Wheels (step 6): source decided (pre-built wheels in `GLB_PRD_LH_ManagementEnvironment/Files/To_install`, FET only). Still open: SPN read access to the PRD management lakehouse, env0 auth mode (secret vs OIDC) and `python3` on the runner, content/owner of `sparksettings.json`, body format of `importExternalLibraries`. | `scripts/environment_libraries_sync.py`, `modules/environment`, `fet.yaml` -> `libraries`; [Tracking G07–G10](AUTOMATION_FLOW_GAPS.md) | Automation flow step 6 |
