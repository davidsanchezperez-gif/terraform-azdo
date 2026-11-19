terraform {
  required_providers {
    fabric = {
      source  = "microsoft/fabric"
      version = "~> 1.0"
    }
  }
}

removed {
  from = fabric_deployment_pipeline.this
  lifecycle {
    destroy = false
  }
}

removed {
  from = fabric_deployment_pipeline_role_assignment.admin
  lifecycle {
    destroy = false
  }
}

removed {
  from = fabric_deployment_pipeline_role_assignment.admins
  lifecycle {
    destroy = false
  }
}
