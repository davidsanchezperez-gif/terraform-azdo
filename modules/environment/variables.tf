variable "name" {
  type        = string
  description = "Fabric environment name (selected configuration -> artifacts[].name)."
}

variable "workspace_id" {
  type        = string
  description = "ID of the workspace it belongs to."
}

variable "libraries" {
  type = object({
    source_workspace_id = string
    source_lakehouse_id = string
    source_path         = optional(string, "Files/To_install")
    public_libraries    = optional(string, "PublicLibraries/environment.yml")
    prune               = optional(bool, true)
    revision            = optional(string, "1")
  })
  description = "Central OneLake library store to reconcile into this Environment (artifacts[].libraries). null = libraries not managed."
  default     = null
}

variable "library_sync_enabled" {
  type        = bool
  description = "Whether the library reconciliation script may run (root var.environment_library_sync_enabled)."
  default     = false
}

variable "library_sync_script" {
  type        = string
  description = "Path to scripts/environment_libraries_sync.py."
  default     = ""
}
