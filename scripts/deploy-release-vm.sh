#!/usr/bin/env bash
set -Eeuo pipefail

# Executed by Azure Run Command on the exact VM resource ID.
# Arguments: version commit zip-blob checksum-blob expected-sha storage-account container vm-mi-client-id build-id [simulate-failure]
if [[ "$#" -lt 9 ]]; then
  echo "Usage: deploy-release-vm.sh VERSION COMMIT ZIP_BLOB CHECKSUM_BLOB SHA256 STORAGE_ACCOUNT CONTAINER VM_MI_CLIENT_ID BUILD_ID [SIMULATE_FAILURE]"
  exit 64
fi
RELEASE_VERSION="$1"
COMMIT_SHA="$2"
ZIP_BLOB="$3"
CHECKSUM_BLOB="$4"
EXPECTED_SHA="$5"
STORAGE_ACCOUNT="$6"
BLOB_CONTAINER="$7"
VM_MI_CLIENT_ID="$8"
BUILD_ID="$9"
SIMULATE_FAILURE="${10:-false}"

ROOT_DIR="/var/www/roomwise"
RELEASES_DIR="$ROOT_DIR/releases"
CURRENT_LINK="$ROOT_DIR/current"
LOG_DIR="/var/log/roomwise"
LOG_FILE="$LOG_DIR/deployments.csv"
ZIP_FILE_NAME="$(basename "$ZIP_BLOB")"
RELEASE_ID="$(basename "$ZIP_BLOB" .zip)"
RELEASE_DIR="$RELEASES_DIR/$RELEASE_ID"
WORK_DIR=""
PREVIOUS_TARGET=""
SWITCHED=false
RESULT_RECORDED=false

[[ "$RELEASE_VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "Invalid semantic version."; exit 64; }
[[ "$COMMIT_SHA" =~ ^[0-9a-f]{40}$ ]] || { echo "Commit SHA must be 40 lowercase hexadecimal characters."; exit 64; }
[[ "$EXPECTED_SHA" =~ ^[0-9a-f]{64}$ ]] || { echo "Expected SHA-256 must be 64 lowercase hexadecimal characters."; exit 64; }
[[ "$RELEASE_ID" =~ ^RoomWise-[0-9A-Za-z.-]+$ ]] || { echo "Release ID contains unexpected characters."; exit 64; }
[[ "$BUILD_ID" =~ ^[0-9]+$ ]] || { echo "BUILD_ID must be numeric."; exit 64; }
[[ "$SIMULATE_FAILURE" == "true" || "$SIMULATE_FAILURE" == "false" ]] || { echo "SIMULATE_FAILURE must be true or false."; exit 64; }

mkdir -p "$RELEASES_DIR" "$LOG_DIR"
chmod 0750 "$LOG_DIR"
utc_now() { date -u +"%Y-%m-%dT%H:%M:%SZ"; }
DEPLOY_STARTED_UTC="$(utc_now)"
record_result() {
  local result="$1" previous="$2" current="$3"
  if [[ ! -f "$LOG_FILE" ]]; then
    printf 'build_id,started_utc,completed_utc,release_id,version,commit,previous_release,current_release,status\n' >> "$LOG_FILE"
  fi
  printf '"%s","%s","%s","%s","%s","%s","%s","%s","%s"\n' "$BUILD_ID" "$DEPLOY_STARTED_UTC" "$(utc_now)" "$RELEASE_ID" "$RELEASE_VERSION" "$COMMIT_SHA" "$previous" "$current" "$result" >> "$LOG_FILE"
  RESULT_RECORDED=true
}
rollback_release() {
  if [[ -n "$PREVIOUS_TARGET" && -d "$PREVIOUS_TARGET" ]]; then
    ln -s "$PREVIOUS_TARGET" "$CURRENT_LINK.rollback"
    mv -Tf "$CURRENT_LINK.rollback" "$CURRENT_LINK"
  else
    rm -f "$CURRENT_LINK"
  fi
  SWITCHED=false
}
cleanup() {
  if [[ -n "$WORK_DIR" && -d "$WORK_DIR" ]]; then rm -rf "$WORK_DIR"; fi
}
on_exit() {
  local exit_code=$?
  trap - EXIT
  cleanup
  if [[ "$RESULT_RECORDED" != "true" ]]; then
    local result="FAILED"
    [[ "$exit_code" -eq 0 ]] && result="SUCCESS"
    local current
    current="$(readlink -f "$CURRENT_LINK" 2>/dev/null || echo none)"
    record_result "$result" "${PREVIOUS_TARGET:-none}" "$current" || true
  fi
  echo "ROOMWISE_DEPLOYMENT_LOG_BEGIN"
  tail -n 10 "$LOG_FILE" || true
  echo "ROOMWISE_DEPLOYMENT_LOG_END"
  exit "$exit_code"
}
trap on_exit EXIT

exec 9>/var/lock/roomwise-deploy.lock
flock -n 9 || { echo "Another RoomWise deployment is already running."; exit 75; }

PREVIOUS_TARGET="$(readlink -f "$CURRENT_LINK" 2>/dev/null || true)"
if [[ "$PREVIOUS_TARGET" == "$RELEASE_DIR" ]] &&
   curl --fail --silent --show-error http://127.0.0.1/health.json >/dev/null; then
  record_result "SUCCESS_ALREADY_ACTIVE" "$PREVIOUS_TARGET" "$PREVIOUS_TARGET"
  echo "ROOMWISE_DEPLOY_RESULT=SUCCESS release=$RELEASE_ID already_active=true"
  exit 0
fi
if [[ -d "$RELEASE_DIR" && "$PREVIOUS_TARGET" != "$RELEASE_DIR" ]]; then
  rm -rf -- "$RELEASE_DIR"
fi

for required_command in az curl unzip sha256sum python3 awk flock; do
  command -v "$required_command" >/dev/null || { echo "Required command is missing: $required_command"; exit 1; }
done

echo "Logging in to Azure with the attached VM managed identity."
az login --identity --client-id "$VM_MI_CLIENT_ID" --allow-no-subscriptions --output none
WORK_DIR="$(mktemp -d "$RELEASES_DIR/.staging.XXXXXX")"
ZIP_PATH="$WORK_DIR/$ZIP_FILE_NAME"
CHECKSUM_PATH="$WORK_DIR/release.sha256"

echo "Downloading private release artifact from Blob Storage."
az storage blob download --account-name "$STORAGE_ACCOUNT" --container-name "$BLOB_CONTAINER" --name "$ZIP_BLOB" --file "$ZIP_PATH" --auth-mode login --overwrite true --only-show-errors --output none
az storage blob download --account-name "$STORAGE_ACCOUNT" --container-name "$BLOB_CONTAINER" --name "$CHECKSUM_BLOB" --file "$CHECKSUM_PATH" --auth-mode login --overwrite true --only-show-errors --output none

CHECKSUM_FROM_BLOB="$(awk 'NR == 1 {print $1}' "$CHECKSUM_PATH")"
ACTUAL_SHA="$(sha256sum "$ZIP_PATH" | awk '{print $1}')"
if [[ "$CHECKSUM_FROM_BLOB" != "$EXPECTED_SHA" || "$ACTUAL_SHA" != "$EXPECTED_SHA" ]]; then
  echo "Checksum verification failed. No release was activated."
  record_result "CHECKSUM_FAILED" "$PREVIOUS_TARGET" "$PREVIOUS_TARGET"
  echo "ROOMWISE_DEPLOY_RESULT=FAILED reason=checksum"
  exit 1
fi

mkdir "$WORK_DIR/unpacked"
unzip -q "$ZIP_PATH" -d "$WORK_DIR/unpacked"
python3 - "$WORK_DIR/unpacked/health.json" "$WORK_DIR/unpacked/version.json" "$RELEASE_VERSION" "$COMMIT_SHA" <<'PY'
import json
import sys
health_path, version_path, expected_version, expected_commit = sys.argv[1:]
with open(health_path, encoding="utf-8") as handle:
    health = json.load(handle)
with open(version_path, encoding="utf-8") as handle:
    version = json.load(handle)
assert health.get("status") == "ok", "health.json status is not ok"
assert health.get("application") == "RoomWise", "health.json application mismatch"
assert version.get("version") == expected_version, "release version mismatch"
assert version.get("commit") == expected_commit, "release commit mismatch"
PY

mv "$WORK_DIR/unpacked" "$RELEASE_DIR"
PREVIOUS_TARGET="$(readlink -f "$CURRENT_LINK" 2>/dev/null || true)"
ln -s "$RELEASE_DIR" "$CURRENT_LINK.next"
mv -Tf "$CURRENT_LINK.next" "$CURRENT_LINK"
SWITCHED=true

VERIFY_OK=true
if [[ "$SIMULATE_FAILURE" == "true" ]]; then
  echo "Controlled rollback rehearsal requested: forcing a post-switch verification failure."
  VERIFY_OK=false
else
  HTTP_STATUS="$(curl --silent --output /dev/null --write-out '%{http_code}' --max-time 10 http://127.0.0.1/ || true)"
  [[ "$HTTP_STATUS" == "200" ]] || { echo "Homepage HTTP status was $HTTP_STATUS, expected 200."; VERIFY_OK=false; }
  for asset in logic.js app.js styles.css; do
    if ! curl --fail --silent --show-error --max-time 10 "http://127.0.0.1/$asset" >/dev/null; then
      echo "Required asset verification failed: $asset"
      VERIFY_OK=false
    fi
  done
  if ! curl --fail --silent --show-error --max-time 10 http://127.0.0.1/health.json | python3 -c 'import json,sys; d=json.load(sys.stdin); assert d.get("status") == "ok" and d.get("application") == "RoomWise"'; then
    echo "Post-switch health endpoint validation failed."
    VERIFY_OK=false
  fi
  if ! curl --fail --silent --show-error --max-time 10 http://127.0.0.1/version.json | python3 -c 'import json,sys; d=json.load(sys.stdin); assert d.get("version") == sys.argv[1] and d.get("commit") == sys.argv[2]' "$RELEASE_VERSION" "$COMMIT_SHA"; then
    echo "Post-switch version or commit validation failed."
    VERIFY_OK=false
  fi
fi

if [[ "$VERIFY_OK" != "true" ]]; then
  rollback_release
  CURRENT_AFTER="$(readlink -f "$CURRENT_LINK" 2>/dev/null || echo none)"
  record_result "ROLLED_BACK" "$PREVIOUS_TARGET" "$CURRENT_AFTER"
  echo "ROOMWISE_DEPLOY_RESULT=ROLLED_BACK release=$RELEASE_ID current=$CURRENT_AFTER"
  exit 1
fi

CURRENT_AFTER="$(readlink -f "$CURRENT_LINK")"
record_result "SUCCESS" "$PREVIOUS_TARGET" "$CURRENT_AFTER"
echo "ROOMWISE_DEPLOY_RESULT=SUCCESS release=$RELEASE_ID version=$RELEASE_VERSION commit=$COMMIT_SHA"
