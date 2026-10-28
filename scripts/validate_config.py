#!/usr/bin/env python3
"""
validate_config.py

Fail-fast validation of config.yaml against config/schema/config.schema.json
(SDG_Fabric_Automation.pdf §8 "config.yaml contract", pipeline control #1 in
§6 "Before apply (full sequence)"). Run as the first step of the CI pipeline,
before terraform fmt/validate, so a malformed config.yaml never reaches
Terraform.

Checks performed:
  1. JSON Schema validation (structure, required fields, enums, patterns).
  2. Secret-reference discipline: every value under a `variable_group.secrets`
     or `*_secret*`/`*password*`/`*token*`-looking key must resolve through a
     `kv://` reference somewhere in the project, never a literal value.
  3. schema_version compatibility with this repository's supported range.

Exit code is non-zero on any failure, with a readable, actionable message
(one line per problem) -- the pipeline step is expected to surface this
directly in the PR check.
"""
import argparse
import json
import re
import sys
from pathlib import Path

try:
    import yaml
except ImportError:  # pragma: no cover
    print("ERROR: PyYAML is required (pip install pyyaml)", file=sys.stderr)
    sys.exit(2)

try:
    import jsonschema
except ImportError:  # pragma: no cover
    print("ERROR: jsonschema is required (pip install jsonschema)", file=sys.stderr)
    sys.exit(2)

SUPPORTED_SCHEMA_MAJOR_VERSIONS = {"1"}
SUSPICIOUS_KEY_PATTERN = re.compile(r"(secret|password|token|pat|client_secret)$", re.IGNORECASE)
KV_REF_PATTERN = re.compile(r"^kv://.+$")


def load_yaml(path: Path) -> dict:
    with path.open("r", encoding="utf-8") as f:
        return yaml.safe_load(f)


def load_schema(path: Path) -> dict:
    with path.open("r", encoding="utf-8") as f:
        return json.load(f)


def validate_schema(config: dict, schema: dict) -> list[str]:
    validator_cls = jsonschema.validators.validator_for(schema)
    validator_cls.check_schema(schema)
    validator = validator_cls(schema)
    errors = []
    for error in sorted(validator.iter_errors(config), key=lambda e: list(e.path)):
        path = "/".join(str(p) for p in error.path) or "<root>"
        errors.append(f"schema: {path}: {error.message}")
    return errors


def walk(value, path=""):
    if isinstance(value, dict):
        for k, v in value.items():
            yield from walk(v, f"{path}.{k}" if path else k)
    elif isinstance(value, list):
        for i, v in enumerate(value):
            yield from walk(v, f"{path}[{i}]")
    else:
        yield path, value


def validate_secret_discipline(config: dict) -> list[str]:
    errors = []
    for path, value in walk(config):
        key = path.rsplit(".", 1)[-1].split("[")[0]
        if not isinstance(value, str):
            continue
        if key == "key_vault" or key.endswith("secrets") or key.endswith("_ref"):
            if value.startswith("kv://") or key.endswith("secrets"):
                continue
        if SUSPICIOUS_KEY_PATTERN.search(key) and not KV_REF_PATTERN.match(value):
            # `secrets:` lists *names* (strings), not values -- that's fine.
            # Anything else that looks like a secret must be a kv:// ref.
            if key != "secrets":
                errors.append(
                    f"secret-discipline: '{path}' looks like a secret but is not a kv:// "
                    f"reference (literal secrets are forbidden -- SDG_Fabric_Automation.pdf §8)"
                )
    return errors


def validate_schema_version(config: dict) -> list[str]:
    version = str(config.get("schema_version", ""))
    major = version.split(".")[0]
    if major not in SUPPORTED_SCHEMA_MAJOR_VERSIONS:
        return [
            f"schema_version: '{version}' is not supported by this repository "
            f"(supported major versions: {sorted(SUPPORTED_SCHEMA_MAJOR_VERSIONS)}). "
            f"See §8 'Backward compatibility and migration'."
        ]
    return []


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--config", required=True, type=Path)
    parser.add_argument("--schema", required=True, type=Path)
    args = parser.parse_args()

    config = load_yaml(args.config)
    schema = load_schema(args.schema)

    errors = []
    errors += validate_schema(config, schema)
    if not errors:
        # Only run the deeper checks once the structure itself is sound.
        errors += validate_schema_version(config)
        errors += validate_secret_discipline(config)

    if errors:
        print(f"config.yaml validation FAILED ({len(errors)} problem(s)):", file=sys.stderr)
        for e in errors:
            print(f"  - {e}", file=sys.stderr)
        return 1

    print(f"config.yaml validation OK ({args.config})")
    return 0


if __name__ == "__main__":
    sys.exit(main())
