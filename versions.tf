terraform {
  required_version = ">= 1.12.2"

  required_providers {
    # [TO CONFIRM] Pin the exact version with DSI before using this
    # scaffold against a real environment (section 3: "Provider versioning").
    fabric = {
      source  = "microsoft/fabric"
      version = "1.14.0"
    }
    azuredevops = {
      source  = "microsoft/azuredevops"
      version = "1.16.0"
    }
  }
}
