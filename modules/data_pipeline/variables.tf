variable "name" {
  type        = string
  description = "Data pipeline name (selected configuration -> artifacts[].name)."
}

variable "workspace_id" {
  type        = string
  description = "ID of the workspace it belongs to."
}
