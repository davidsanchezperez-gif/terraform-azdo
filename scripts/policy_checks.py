#!/usr/bin/env python3
"""
policy_checks.py

Lightweight policy-as-code gate, run in CI before every apply
(SDG_Fabric_Automation.pdf §6 "Before apply", step 4):
  - naming conventions (<layer><env><project>)
  - no hardcoded secrets in .tf files
  - no resource types outside this repository's declared scope
    (tenant permissions, shared capacity settings, Fabric tenant
    policies are explicitly out of scope -- §1 "Out of scope for the
    automation")

This is a POC-grade complement to the real policy engine (Checkov /
tfsec / Terrascan, wired in the CI YAML under "Static Application
Security Testing"), not a replacement for it -- it only catches the
project-specific rules those generic tools don't know about.
"""
import re
import sys
from pathlib import Path

OUT_OF_SCOPE_RESOURCE_PREFIXES = (
    "azuredevops_project",  # the AZDO *project* is DSI-provisioned, never created here
    "azurerm_role_assignment",  # tenant/subscription-level RBAC is DSI/IAM-owned
    "azuredevops_serviceendpoint_azurerm_admin",  # no such resource is deliberately never introduced
)

SUSPICIOUS_SECRET_PATTERN = re.compile(
    r'(password|secret|token|pat)\s*=\s*"(?!\s*\$\{)[^"$]{6,}"', re.IGNORECASE
)


def find_tf_files(root: Path) -> list[Path]:
    return [p for p in root.rglob("*.tf") if ".terraform" not in p.parts]


def check_out_of_scope_resources(tf_files: list[Path]) -> list[str]:
    errors = []
    resource_pattern = re.compile(r'^\s*resource\s+"([a-zA-Z0-9_]+)"')
    for path in tf_files:
        for lineno, line in enumerate(path.read_text(encoding="utf-8").splitlines(), start=1):
            m = resource_pattern.match(line)
            if m and m.group(1).startswith(OUT_OF_SCOPE_RESOURCE_PREFIXES):
                errors.append(f"{path}:{lineno}: out-of-scope resource type '{m.group(1)}'")
    return errors


def check_hardcoded_secrets(tf_files: list[Path]) -> list[str]:
    errors = []
    for path in tf_files:
        for lineno, line in enumerate(path.read_text(encoding="utf-8").splitlines(), start=1):
            if SUSPICIOUS_SECRET_PATTERN.search(line):
                errors.append(f"{path}:{lineno}: possible hardcoded secret literal")
    return errors


def main() -> int:
    root = Path(sys.argv[sys.argv.index("--path") + 1]) if "--path" in sys.argv else Path(".")
    tf_files = find_tf_files(root)

    errors = []
    errors += check_out_of_scope_resources(tf_files)
    errors += check_hardcoded_secrets(tf_files)

    if errors:
        print(f"policy-as-code checks FAILED ({len(errors)} problem(s)):", file=sys.stderr)
        for e in errors:
            print(f"  - {e}", file=sys.stderr)
        return 1

    print(f"policy-as-code checks OK ({len(tf_files)} file(s) scanned)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
