#!/usr/bin/env python3
"""
environment_libraries_sync.py

Reconciles the libraries of a Fabric Spark Environment with the central
library store maintained by the platform team in OneLake
(GLB_PRD_LH_ManagementEnvironment/Files/To_install):

  * every top-level ``*.whl`` in the source folder is a custom library;
  * ``PublicLibraries/environment.yml`` holds the external (PyPI/conda)
    libraries.

Terraform resolves the IDs and decides *when* to run (terraform_data in
modules/environment); this script only applies the changes Terraform cannot
make, because the microsoft/fabric provider does not manage Environment
libraries. It is idempotent:

  1. waits until no other publish is running on the environment;
  2. uploads missing wheels and (with --prune, the default) deletes staged
     wheels that are no longer in the source;
  3. imports environment.yml only when it differs from the staged one;
  4. publishes only if staging changed, the published wheel set differs from
     the source or the last publish failed, and waits for the result.

Authentication (no credentials in code or arguments):
  * FABRIC_TENANT_ID + FABRIC_CLIENT_ID + FABRIC_CLIENT_SECRET (the same
    variables env0 injects for the fabric provider) -> client credentials;
  * otherwise ``az account get-access-token`` (local runs).
  [TO CONFIRM] whether env0 authenticates the provider with OIDC instead of a
  client secret; if so, add that flow here.

Standard library only, so it runs on the env0 runner without extra packages.
"""
from __future__ import annotations

import argparse
import json
import os
import subprocess
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
from dataclasses import dataclass, field
from typing import Callable, Iterable, Protocol

FABRIC_API = "https://api.fabric.microsoft.com/v1"
ONELAKE_DFS = "https://onelake.dfs.fabric.microsoft.com"
FABRIC_SCOPE = "https://api.fabric.microsoft.com/.default"
STORAGE_SCOPE = "https://storage.azure.com/.default"

PUBLISH_IN_PROGRESS = {"Running", "Waiting", "Cancelling"}
PUBLISH_FAILED = {"Failed", "Cancelled"}
RETRYABLE_STATUS = {429, 500, 502, 503, 504}


class SyncError(RuntimeError):
    """Unrecoverable reconciliation error (non-zero exit)."""


# --------------------------------------------------------------------------
# Pure planning logic (unit tested offline)
# --------------------------------------------------------------------------
@dataclass(frozen=True)
class SyncPlan:
    to_upload: tuple[str, ...]
    to_delete: tuple[str, ...]
    import_external: bool

    @property
    def staging_changed(self) -> bool:
        return bool(self.to_upload or self.to_delete or self.import_external)


def select_wheels(entries: Iterable[tuple[str, bool]]) -> set[str]:
    """Keep top-level ``.whl`` file names from (name, is_directory) entries."""
    return {name for name, is_dir in entries if not is_dir and name.lower().endswith(".whl")}


def normalize_yaml(text: str | None) -> str:
    """Whitespace/comment-insensitive form used to compare environment.yml files."""
    if not text:
        return ""
    lines = []
    for raw in text.replace("\r\n", "\n").split("\n"):
        line = raw.split("#", 1)[0].rstrip()
        if line.strip():
            lines.append(line)
    return "\n".join(lines)


def build_plan(
    desired_wheels: set[str],
    staged_custom: set[str],
    desired_yaml: str | None,
    staged_yaml: str | None,
    prune: bool,
) -> SyncPlan:
    staged_wheels = {n for n in staged_custom if n.lower().endswith(".whl")}
    to_delete = sorted(staged_wheels - desired_wheels) if prune else []
    import_external = desired_yaml is not None and normalize_yaml(desired_yaml) != normalize_yaml(staged_yaml)
    return SyncPlan(
        to_upload=tuple(sorted(desired_wheels - staged_custom)),
        to_delete=tuple(to_delete),
        import_external=import_external,
    )


def needs_publish(plan: SyncPlan, desired_wheels: set[str], published_custom: set[str], last_state: str | None) -> bool:
    published_wheels = {n for n in published_custom if n.lower().endswith(".whl")}
    return plan.staging_changed or published_wheels != desired_wheels or last_state in PUBLISH_FAILED


# --------------------------------------------------------------------------
# Interfaces (real HTTP implementations below, fakes in tests)
# --------------------------------------------------------------------------
class LibrarySource(Protocol):
    def list_entries(self) -> list[tuple[str, bool]]: ...
    def read(self, relative_path: str) -> bytes: ...


class EnvironmentApi(Protocol):
    def publish_state(self) -> str | None: ...
    def staged_custom(self) -> set[str]: ...
    def published_custom(self) -> set[str]: ...
    def staged_external_yaml(self) -> str | None: ...
    def upload_custom(self, name: str, content: bytes) -> None: ...
    def delete_custom(self, name: str) -> None: ...
    def import_external(self, content: bytes) -> None: ...
    def publish(self) -> None: ...


def wait_publish_idle(env: EnvironmentApi, timeout_s: int, poll_s: int, sleep: Callable[[float], None]) -> str | None:
    deadline = time.monotonic() + timeout_s
    state = env.publish_state()
    while state in PUBLISH_IN_PROGRESS:
        if time.monotonic() > deadline:
            raise SyncError(f"Environment publish still '{state}' after {timeout_s}s.")
        sleep(poll_s)
        state = env.publish_state()
    return state


@dataclass
class SyncResult:
    plan: SyncPlan
    published: bool
    final_state: str | None
    log: list[str] = field(default_factory=list)


def sync(
    source: LibrarySource,
    env: EnvironmentApi,
    public_libraries_path: str | None,
    prune: bool = True,
    dry_run: bool = False,
    timeout_s: int = 1800,
    poll_s: int = 20,
    sleep: Callable[[float], None] = time.sleep,
    out: Callable[[str], None] = print,
) -> SyncResult:
    desired_wheels = select_wheels(source.list_entries())
    if not desired_wheels:
        # Refuse to prune everything because of an empty/unreadable source.
        raise SyncError("No .whl files found in the source folder; refusing to reconcile.")

    desired_yaml = source.read(public_libraries_path).decode("utf-8") if public_libraries_path else None

    last_state = wait_publish_idle(env, timeout_s, poll_s, sleep)
    plan = build_plan(desired_wheels, env.staged_custom(), desired_yaml, env.staged_external_yaml(), prune)
    publish = needs_publish(plan, desired_wheels, env.published_custom(), last_state)

    for name in plan.to_upload:
        out(f"upload  {name}")
    for name in plan.to_delete:
        out(f"delete  {name}")
    if plan.import_external:
        out(f"import  {public_libraries_path}")
    out(f"publish {'yes' if publish else 'no (already in sync)'}")

    if dry_run or not publish:
        return SyncResult(plan, published=False, final_state=last_state)

    for name in plan.to_upload:
        env.upload_custom(name, source.read(name))
    for name in plan.to_delete:
        env.delete_custom(name)
    if plan.import_external and desired_yaml is not None:
        env.import_external(desired_yaml.encode("utf-8"))

    env.publish()
    final_state = wait_publish_idle(env, timeout_s, poll_s, sleep)
    if final_state != "Success":
        raise SyncError(f"Environment publish finished with state '{final_state}'. Check the publish log in Fabric.")
    out("publish Success")
    return SyncResult(plan, published=True, final_state=final_state)


# --------------------------------------------------------------------------
# HTTP implementation
# --------------------------------------------------------------------------
class TokenProvider:
    def __init__(self) -> None:
        self._cache: dict[str, tuple[str, float]] = {}

    def get(self, scope: str) -> str:
        token, expires = self._cache.get(scope, ("", 0.0))
        if token and expires - 300 > time.time():
            return token
        token, expires = self._client_credentials(scope) or self._az_cli(scope)
        self._cache[scope] = (token, expires)
        return token

    @staticmethod
    def _client_credentials(scope: str) -> tuple[str, float] | None:
        tenant = os.environ.get("FABRIC_TENANT_ID")
        client_id = os.environ.get("FABRIC_CLIENT_ID")
        secret = os.environ.get("FABRIC_CLIENT_SECRET")
        if not (tenant and client_id and secret):
            return None
        body = urllib.parse.urlencode(
            {"grant_type": "client_credentials", "client_id": client_id, "client_secret": secret, "scope": scope}
        ).encode()
        req = urllib.request.Request(
            f"https://login.microsoftonline.com/{tenant}/oauth2/v2.0/token", data=body, method="POST"
        )
        with urllib.request.urlopen(req, timeout=60) as resp:
            payload = json.load(resp)
        return payload["access_token"], time.time() + int(payload.get("expires_in", 3600))

    @staticmethod
    def _az_cli(scope: str) -> tuple[str, float]:
        resource = scope.removesuffix("/.default")
        try:
            raw = subprocess.run(
                ["az", "account", "get-access-token", "--resource", resource, "-o", "json"],
                check=True, capture_output=True, text=True,
            ).stdout
        except (OSError, subprocess.CalledProcessError) as exc:
            raise SyncError("No FABRIC_* credentials in the environment and 'az' login is not available.") from exc
        payload = json.loads(raw)
        return payload["accessToken"], float(payload.get("expires_on", time.time() + 1800))


class Http:
    def __init__(self, tokens: TokenProvider, max_retries: int = 5) -> None:
        self.tokens = tokens
        self.max_retries = max_retries

    def call(
        self, method: str, url: str, scope: str, body: bytes | None = None,
        headers: dict[str, str] | None = None, allow_404: bool = False,
    ) -> tuple[int, dict[str, str], bytes]:
        for attempt in range(self.max_retries + 1):
            req = urllib.request.Request(url, data=body, method=method)
            req.add_header("Authorization", f"Bearer {self.tokens.get(scope)}")
            for key, value in (headers or {}).items():
                req.add_header(key, value)
            try:
                with urllib.request.urlopen(req, timeout=300) as resp:
                    return resp.status, dict(resp.headers), resp.read()
            except urllib.error.HTTPError as exc:
                payload = exc.read()
                if allow_404 and exc.code == 404:
                    return 404, dict(exc.headers), payload
                if exc.code in RETRYABLE_STATUS and attempt < self.max_retries:
                    time.sleep(int(exc.headers.get("Retry-After", 2 ** (attempt + 1))))
                    continue
                raise SyncError(f"{method} {url} -> HTTP {exc.code}: {payload[:500]!r}") from exc
        raise SyncError(f"{method} {url}: retries exhausted")


class OneLakeSource:
    """Reads a folder of a lakehouse through the OneLake DFS (ADLS Gen2) API."""

    def __init__(self, http: Http, workspace_id: str, lakehouse_id: str, folder: str) -> None:
        self.http = http
        self.workspace_id = workspace_id
        self.prefix = f"{lakehouse_id}/{folder.strip('/')}"

    def list_entries(self) -> list[tuple[str, bool]]:
        entries: list[tuple[str, bool]] = []
        continuation = None
        while True:
            query = {"resource": "filesystem", "recursive": "false", "directory": self.prefix}
            if continuation:
                query["continuation"] = continuation
            url = f"{ONELAKE_DFS}/{self.workspace_id}?{urllib.parse.urlencode(query)}"
            _, headers, raw = self.http.call("GET", url, STORAGE_SCOPE, headers={"x-ms-version": "2021-06-08"})
            for item in json.loads(raw or b"{}").get("paths", []):
                name = item["name"].rsplit("/", 1)[-1]
                entries.append((name, str(item.get("isDirectory", "false")).lower() == "true"))
            continuation = {k.lower(): v for k, v in headers.items()}.get("x-ms-continuation")
            if not continuation:
                return entries

    def read(self, relative_path: str) -> bytes:
        path = urllib.parse.quote(f"{self.prefix}/{relative_path.lstrip('/')}")
        url = f"{ONELAKE_DFS}/{self.workspace_id}/{path}"
        _, _, raw = self.http.call("GET", url, STORAGE_SCOPE, headers={"x-ms-version": "2021-06-08"})
        return raw


class FabricEnvironmentApi:
    def __init__(self, http: Http, workspace_id: str, environment_id: str) -> None:
        self.http = http
        self.base = f"{FABRIC_API}/workspaces/{workspace_id}/environments/{environment_id}"

    def _json(self, method: str, url: str, allow_404: bool = False) -> dict:
        status, _, raw = self.http.call(method, url, FABRIC_SCOPE, allow_404=allow_404)
        return {} if status == 404 or not raw else json.loads(raw)

    def _list(self, url: str) -> list[dict]:
        items: list[dict] = []
        while url:
            payload = self._json("GET", url, allow_404=True)  # EnvironmentLibrariesNotFound -> empty
            items.extend(payload.get("libraries", []))
            next_url = payload.get("continuationUri")
            url = next_url if next_url and next_url != "null" else ""
        return items

    @staticmethod
    def _custom(items: list[dict]) -> set[str]:
        return {i["name"] for i in items if i.get("libraryType") == "Custom"}

    def publish_state(self) -> str | None:
        details = self._json("GET", self.base).get("properties", {}).get("publishDetails", {})
        return details.get("state")

    def staged_custom(self) -> set[str]:
        return self._custom(self._list(f"{self.base}/staging/libraries?beta=false"))

    def published_custom(self) -> set[str]:
        return self._custom(self._list(f"{self.base}/libraries?beta=false"))

    def staged_external_yaml(self) -> str | None:
        status, _, raw = self.http.call(
            "GET", f"{self.base}/staging/libraries/exportExternalLibraries", FABRIC_SCOPE, allow_404=True
        )
        return None if status == 404 else raw.decode("utf-8")

    def upload_custom(self, name: str, content: bytes) -> None:
        url = f"{self.base}/staging/libraries/{urllib.parse.quote(name)}"
        self.http.call("POST", url, FABRIC_SCOPE, body=content, headers={"Content-Type": "application/octet-stream"})

    def delete_custom(self, name: str) -> None:
        self.http.call("DELETE", f"{self.base}/staging/libraries/{urllib.parse.quote(name)}", FABRIC_SCOPE)

    def import_external(self, content: bytes) -> None:
        # [TO CONFIRM] body format: the docs do not state it; octet-stream like Upload Custom Library.
        url = f"{self.base}/staging/libraries/importExternalLibraries"
        self.http.call("POST", url, FABRIC_SCOPE, body=content, headers={"Content-Type": "application/octet-stream"})

    def publish(self) -> None:
        # 200 or 202 (LRO); completion is observed through publish_state().
        self.http.call("POST", f"{self.base}/staging/publish?beta=false", FABRIC_SCOPE, body=b"")


def parse_args(argv: list[str] | None = None) -> argparse.Namespace:
    p = argparse.ArgumentParser(description="Reconcile Fabric Environment libraries with a OneLake folder.")
    p.add_argument("--workspace-id", required=True, help="Workspace of the target Environment.")
    p.add_argument("--environment-id", required=True, help="Target Environment ID.")
    p.add_argument("--source-workspace-id", required=True)
    p.add_argument("--source-lakehouse-id", required=True)
    p.add_argument("--source-path", default="Files/To_install", help="Folder holding the .whl files.")
    p.add_argument("--public-libraries", default="PublicLibraries/environment.yml",
                   help="environment.yml relative to --source-path; empty string to skip.")
    p.add_argument("--no-prune", action="store_true", help="Do not delete staged wheels missing from the source.")
    p.add_argument("--dry-run", action="store_true", help="Print the plan without changing anything.")
    p.add_argument("--timeout", type=int, default=1800, help="Seconds to wait for a publish.")
    return p.parse_args(argv)


def main(argv: list[str] | None = None) -> int:
    args = parse_args(argv)
    http = Http(TokenProvider())
    source = OneLakeSource(http, args.source_workspace_id, args.source_lakehouse_id, args.source_path)
    env = FabricEnvironmentApi(http, args.workspace_id, args.environment_id)
    try:
        sync(source, env, args.public_libraries or None, prune=not args.no_prune,
             dry_run=args.dry_run, timeout_s=args.timeout)
    except SyncError as exc:
        print(f"environment_libraries_sync: ERROR: {exc}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
