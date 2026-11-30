variable "repository_id" {
  type        = string
  default     = null
  description = "Plan-time repository ID for native imports; standalone calls may use the module lookup."
}

variable "config" {
  description = "AZDO bootstrap contract. Projects, repositories, service connections and shared approval environments remain DSI-owned."
  type = object({
    project_id = string
    management = optional(object({
      branches                           = optional(bool, true)
      scaffold_files                     = optional(bool, true)
      pipelines                          = optional(bool, true)
      branch_policies                    = optional(bool, true)
      branch_permissions                 = optional(bool, true)
      template_repository_authorizations = optional(bool, true)
      environment_authorizations         = optional(bool, true)
      additional_authorizations          = optional(bool, true)
    }), {})
    repository = object({
      name               = string
      default_branch     = optional(string, "main")
      existing_branches  = optional(set(string), [])
      unmanaged_branches = optional(set(string), [])
      scaffold = object({
        branch           = string
        source_dir       = string
        pipelines_branch = optional(string)
        exclude_paths    = optional(set(string), [])
      })
    })
    scaffold_parameters = object({
      agent_pool               = string
      variable_groups          = list(string)
      approval_environment     = string
      build_pipeline_name      = string
      sonar_service_connection = string
      key_vault_url            = string
      template_project_name    = string
      template_repository_name = string
      template_repository_ref  = optional(string, "refs/heads/main")
      template_project_id      = optional(string)
    })
    pipelines = map(object({
      yaml_path          = string
      authorize_approval = optional(bool, false)
      queue_status       = optional(string, "paused")
    }))
    branch_policy = object({
      branch                        = string
      min_reviewers                 = optional(number, 2)
      require_comment_resolution    = optional(bool, true)
      squash_merge_only             = optional(bool, true)
      require_codeowners            = optional(bool, true)
      codeowners_emails             = optional(list(string), [])
      build_validation_pipeline     = string
      required_reviewer_ids         = optional(list(string), [])
      contributors_group_descriptor = optional(string)
    })
    additional_authorizations = optional(map(object({
      resource_id = string
      type        = string
      pipelines   = set(string)
    })), {})
  })

  validation {
    condition = alltrue([
      for branch in var.config.repository.existing_branches :
      branch != var.config.repository.default_branch && contains([
        var.config.repository.scaffold.branch,
        var.config.branch_policy.branch,
        coalesce(var.config.repository.scaffold.pipelines_branch, var.config.repository.scaffold.branch),
      ], branch)
    ])
    error_message = "existing_branches must contain only managed scaffold/policy/pipeline branches, never the default branch."
  }
  validation {
    condition = (
      length(setintersection(
        toset([for branch in var.config.repository.existing_branches : lower(branch)]),
        toset([for branch in var.config.repository.unmanaged_branches : lower(branch)])
      )) == 0 &&
      !contains([for branch in var.config.repository.unmanaged_branches : lower(branch)], lower(var.config.repository.scaffold.branch))
    )
    error_message = "unmanaged_branches cannot overlap existing_branches or include the scaffold branch, which receives Git writes."
  }
  validation {
    condition     = contains(keys(var.config.pipelines), var.config.branch_policy.build_validation_pipeline)
    error_message = "build_validation_pipeline must name a configured pipeline."
  }
  validation {
    condition = (
      var.config.repository.scaffold.branch != var.config.repository.default_branch &&
      var.config.repository.scaffold.branch != var.config.branch_policy.branch
    )
    error_message = "Use an unprotected scaffold branch distinct from both the default and policy branches."
  }
  validation {
    condition     = var.config.branch_policy.min_reviewers >= 1 && floor(var.config.branch_policy.min_reviewers) == var.config.branch_policy.min_reviewers
    error_message = "min_reviewers must be a positive integer."
  }
  validation {
    condition = alltrue(flatten([
      for authorization in values(var.config.additional_authorizations) : [
        for pipeline in authorization.pipelines : contains(keys(var.config.pipelines), pipeline)
      ]
    ]))
    error_message = "Additional authorizations must reference configured pipelines."
  }
  validation {
    condition     = alltrue([for authorization in values(var.config.additional_authorizations) : contains(["endpoint", "queue", "repository"], authorization.type)])
    error_message = "Additional authorizations support endpoint, queue and repository; variable groups and environments are wired automatically."
  }
  validation {
    condition     = contains(keys(var.config.pipelines), var.config.scaffold_parameters.build_pipeline_name)
    error_message = "scaffold_parameters.build_pipeline_name must name a configured pipeline."
  }
  validation {
    condition     = alltrue([for pipeline in values(var.config.pipelines) : contains(["enabled", "paused", "disabled"], pipeline.queue_status)])
    error_message = "Pipeline queue_status must be enabled, paused or disabled."
  }
}

variable "generated_files" {
  type        = map(string)
  description = "Initial notebook code copied from the exact sources used by the Fabric modules."
  default     = {}
}
