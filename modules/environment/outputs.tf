output "id" {
  value = fabric_environment.this.id
  # Notebooks bound to this Environment wait for settings and libraries.
  depends_on = [fabric_spark_environment_settings.this, terraform_data.library_sync]
}

output "name" {
  value = fabric_environment.this.display_name
}
