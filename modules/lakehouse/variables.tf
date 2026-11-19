variable "name" {
  type        = string
  description = "Lakehouse name (selected configuration -> artifacts[].name)."
}

variable "workspace_id" {
  type        = string
  description = "ID of the workspace it belongs to (selected configuration -> artifacts[].workspace)."
}
