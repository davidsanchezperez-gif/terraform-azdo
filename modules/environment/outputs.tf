output "id" {
  value      = fabric_environment.this.id
  depends_on = [fabric_spark_environment_settings.this]
}

output "name" {
  value = fabric_environment.this.display_name
}
