provider "fabric" {
  # Authenticates via the automation's SPN, managed exclusively by DSI
  # (section 5). No credentials are ever configured in clear text in this
  # repository: they are injected by env0 via environment variables.
}

provider "azuredevops" {
  org_service_url = var.azdo_org_service_url
  # Credentials are injected by env0, never through configuration YAML or tfvars.
}
