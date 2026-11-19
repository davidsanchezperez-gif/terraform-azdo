# Every module that directly uses fabric_* resources must declare its own
# required_providers with an explicit source. Without this, Terraform
# defaults the "fabric" local name to the legacy "hashicorp/fabric"
# namespace instead of "microsoft/fabric" — which is what caused the
# "Unexpected attribute" errors (the module was being validated against
# the wrong/nonexistent provider's schema).
terraform {
  required_providers {
    fabric = {
      source  = "microsoft/fabric"
      version = "~> 1.0"
    }
  }
}
