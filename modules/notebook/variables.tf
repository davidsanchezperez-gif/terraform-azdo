variable "name" {
  type        = string
  description = "Notebook name (selected configuration -> artifacts[].name)."
}

variable "workspace_id" {
  type        = string
  description = "ID of the workspace it belongs to."
}

variable "environment_id" {
  type        = string
  description = "ID of the Fabric Environment attached to the notebook."
}

variable "source_path" {
  type        = string
  description = "Path to the version-controlled Fabric notebook source file."
}
