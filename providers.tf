provider "azuredevops" {
  org_service_url = var.azdo_org_service_url
  # Credentials are injected by env0 via environment variables, never set here.
}
