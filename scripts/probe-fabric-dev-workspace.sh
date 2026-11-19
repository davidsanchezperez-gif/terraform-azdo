#!/usr/bin/env bash
set +x
set -euo pipefail

fail() { printf '%s\n' "$*" >&2; exit 1; }

for tool in curl jq; do
  command -v "$tool" >/dev/null || fail "Missing runner dependency: $tool"
done

tenant=${FABRIC_TENANT_ID:-${ARM_TENANT_ID:-}}
client=${FABRIC_CLIENT_ID:-${ARM_CLIENT_ID:-}}
uuid='^[[:xdigit:]]{8}(-[[:xdigit:]]{4}){3}-[[:xdigit:]]{12}$'
for value in "$tenant" "$client" "${PROBE_PIPELINE_ID:-}" "${PROBE_WORKSPACE_ID:-}"; do
  [[ $value =~ $uuid ]] || fail 'Expected valid UUIDs for the SPN tenant/client, pipeline, and workspace.'
done
[[ -n ${FABRIC_CLIENT_SECRET:-${ARM_CLIENT_SECRET:-}} ]] ||
  fail 'The probe requires the Fabric provider SPN client secret injected by env0; no CLI/user fallback.'

umask 077
scratch=$(mktemp -d)
trap 'rm -f -- "$scratch/body" "$scratch/headers" "$scratch/auth"; rmdir -- "$scratch"' EXIT

request() {
  local operation=$1
  shift
  status=$(curl -q --silent --show-error --connect-timeout 10 --max-time 60 \
    --dump-header "$scratch/headers" --output "$scratch/body" --write-out '%{http_code}' "$@") ||
    fail "$operation transport failure. Inspect the DEV stage before retrying."

  local request_id
  request_id=$(awk 'tolower($1) ~ /^(requestid|request-id|x-ms-request-id|x-ms-correlation-request-id):$/ { sub(/\r$/, "", $2); print $2; exit }' "$scratch/headers")
  request_id=${request_id:-$(jq -r '.requestId // .trace_id // empty' "$scratch/body" 2>/dev/null || true)}
  printf '%s: HTTP %s, Request ID: %s, UTC: %s\n' \
    "$operation" "$status" "${request_id:-unavailable}" "$(date -u +%FT%TZ)" >&2
  if [[ $status != 200 ]]; then
    local error_code
    error_code=$(jq -r '.errorCode // .error // empty' "$scratch/body" 2>/dev/null || true)
    fail "$operation failed. Error code: ${error_code:-unavailable}."
  fi
}

# Keep both credentials out of curl's arguments and Terraform state.
printf '%s' "${FABRIC_CLIENT_SECRET:-${ARM_CLIENT_SECRET:-}}" | request 'SPN token exchange' \
  --data-urlencode 'grant_type=client_credentials' \
  --data-urlencode "client_id=$client" \
  --data-urlencode 'client_secret@-' \
  --data-urlencode 'scope=https://api.fabric.microsoft.com/.default' \
  "https://login.microsoftonline.com/$tenant/oauth2/v2.0/token"
jq -er '.access_token | select(type == "string" and test("^[A-Za-z0-9._~-]+$")) | "Authorization: Bearer \(.)"' \
  "$scratch/body" > "$scratch/auth" || fail 'The token exchange did not return a valid access token.'

stages="https://api.fabric.microsoft.com/v1/deploymentPipelines/$PROBE_PIPELINE_ID/stages"
request 'Read stages before assignment' -H "@$scratch/auth" "$stages"
stage=$(jq -ce '[.value[] | select(.displayName == "DEV")] | select(length == 1) | .[0]' "$scratch/body") ||
  fail 'Expected exactly one DEV stage.'
stage_id=$(printf '%s' "$stage" | jq -er '.id')
[[ $stage_id =~ $uuid ]] || fail 'DEV stage did not return a valid ID.'
assigned=$(printf '%s' "$stage" | jq -er '(.workspaceId // "") | ascii_downcase')
expected=$(printf '%s' "$PROBE_WORKSPACE_ID" | tr '[:upper:]' '[:lower:]')
printf 'Probe target: pipeline=%s stage=DEV/%s workspace=%s SPN client=%s\n' \
  "$PROBE_PIPELINE_ID" "$stage_id" "$PROBE_WORKSPACE_ID" "$client"

if [[ $assigned == "$expected" ]]; then
  printf '%s\n' 'DEV already has the requested workspace. No POST sent; write permission was not tested.'
  exit 0
fi
[[ -z $assigned ]] || fail 'DEV already has a different workspace. No association was changed.'

request 'Assign DEV workspace' -H "@$scratch/auth" -H 'Content-Type: application/json' \
  --data "{\"workspaceId\":\"$PROBE_WORKSPACE_ID\"}" "$stages/$stage_id/assignWorkspace"
request 'Verify DEV assignment' -H "@$scratch/auth" "$stages"
jq -e --arg stage "$stage_id" --arg ws "$PROBE_WORKSPACE_ID" \
  'any(.value[]; .id == $stage and ((.workspaceId // "") | ascii_downcase) == ($ws | ascii_downcase))' \
  "$scratch/body" > /dev/null ||
  fail 'POST succeeded, but the read did not confirm the workspace. Check Fabric before retrying.'
printf '%s\n' 'DEV assignment verified. No content was deployed.'
