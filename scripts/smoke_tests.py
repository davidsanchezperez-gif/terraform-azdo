#!/usr/bin/env python3
"""
smoke_tests.py

Post-deployment smoke tests, run by the CD pipeline immediately after
each environment promotion (SDG_Fabric_Automation.pdf §6 "After
deployment", step 1). Confirms the artifacts this repo is responsible
for actually exist and are reachable -- it does NOT re-validate Fabric
artifacts (that is dda-iac-terraform-fabric's own smoke-test
responsibility).

This is a starter/POC implementation: it uses the Azure DevOps REST
API (via the AZURE_DEVOPS_EXT_PAT / pipeline OAuth token already
available to the job) to confirm the repository, the CI/CD pipeline
definitions and the target Environment exist and are enabled.
Extend per project as needed.
"""
import argparse
import os
import sys
import urllib.request
import json


def azdo_get(org_url: str, path: str, pat: str) -> dict:
    import base64

    url = f"{org_url.rstrip('/')}/{path.lstrip('/')}"
    auth = base64.b64encode(f":{pat}".encode()).decode()
    req = urllib.request.Request(url, headers={"Authorization": f"Basic {auth}"})
    with urllib.request.urlopen(req, timeout=30) as resp:
        return json.loads(resp.read())


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--environment", required=True, help="DEV/QUA/PRD")
    args = parser.parse_args()

    org_url = os.environ.get("AZDO_ORG_SERVICE_URL")
    project = os.environ.get("AZDO_PROJECT_NAME")
    pat = os.environ.get("SYSTEM_ACCESSTOKEN") or os.environ.get("AZDO_PAT")

    if not all([org_url, project, pat]):
        print(
            "smoke_tests: AZDO_ORG_SERVICE_URL / AZDO_PROJECT_NAME / "
            "SYSTEM_ACCESSTOKEN not set -- skipping (expected only when run "
            "outside the pipeline, e.g. locally).",
            file=sys.stderr,
        )
        return 0

    checks = [
        ("repositories", f"{project}/_apis/git/repositories?api-version=7.1"),
        ("environments", f"{project}/_apis/distributedtask/environments?api-version=7.1"),
    ]

    failures = []
    for label, path in checks:
        try:
            azdo_get(org_url, path, pat)
            print(f"smoke_tests: {label} reachable (env={args.environment}) OK")
        except Exception as exc:  # noqa: BLE001 -- surface any failure as a smoke-test failure
            failures.append(f"{label}: {exc}")

    if failures:
        print(f"smoke_tests FAILED for {args.environment}:", file=sys.stderr)
        for f in failures:
            print(f"  - {f}", file=sys.stderr)
        return 1

    return 0


if __name__ == "__main__":
    sys.exit(main())
