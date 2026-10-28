# tflint configuration, run as part of the CI "code quality" stage
# alongside SonarQube (SDG_Fabric_Automation.pdf §6, code-quality
# examples column: "unused variables/outputs, formatting deviations").
#
# Usage: tflint --config=policies/tflint/.tflint.hcl --chdir=.

plugin "terraform" {
  enabled = true
  preset  = "recommended"
}

rule "terraform_naming_convention" {
  enabled = true
  format  = "snake_case"
}

rule "terraform_documented_variables" {
  enabled = true
}

rule "terraform_documented_outputs" {
  enabled = true
}

rule "terraform_typed_variables" {
  enabled = true
}

rule "terraform_unused_declarations" {
  enabled = true
}

rule "terraform_required_version" {
  enabled = true
}

rule "terraform_required_providers" {
  enabled = true
}
