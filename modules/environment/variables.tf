variable "azdo_project_id" {
  type = string
}

variable "name" {
  description = "Name of the EXISTING AZDO Environment (shared approver group), as referenced by the `environment:` key in the release YAML."
  type        = string
}

variable "pipeline_ids" {
  description = "Build definitions allowed to use the environment, keyed by a stable label (e.g. the pipeline name). Keys must be known at plan time; values may be computed."
  type        = map(string)
  default     = {}
}
