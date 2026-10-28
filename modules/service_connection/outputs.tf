output "service_endpoint_id" {
  value = azuredevops_serviceendpoint_azurerm.this.id
}

output "service_endpoint_name" {
  value = azuredevops_serviceendpoint_azurerm.this.service_endpoint_name
}
