output "id" {
  value = data.fabric_workspace.this.id
}

output "name" {
  value = data.fabric_workspace.this.display_name
}

output "capacity_id" {
  description = "Capacity currently assigned to this workspace (read-only; capacity assignment is managed by DSI, not by this repository)."
  value       = data.fabric_workspace.this.capacity_id
}
