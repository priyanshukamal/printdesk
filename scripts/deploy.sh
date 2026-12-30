#!/usr/bin/env bash
# PrintDesk VM-side release deployment. Run as root on the VM.
# Downloads a ZIP from private Blob storage with the VM managed identity,
# verifies SHA256, stages, checks, switches atomically and auto-rolls back.
set -Eeuo pipefail
umask 022
export HOME="${HOME:-/root}"

WEB_ROOT="${PRINTDESK_WEB_ROOT:-/var/www/printdesk}"
STATE_DIR="${PRINTDESK_STATE_DIR:-/var/lib/printdesk}"
LOG_DIR="${PRINTDESK_LOG_DIR:-/var/log/printdesk}"
METRICS_DIR="${PRINTDESK_METRICS_DIR:-/var/lib/node_exporter/textfile_collector}"
LIVE_URL="${PRINTDESK_LIVE_URL:-http://127.0.0.1:80}"
CANDIDATE_URL="${PRINTDESK_CANDIDATE_URL:-http://127.0.0.1:8081}"
KEEP_RELEASES=5

usage() {
  echo "Usage: deploy.sh --storage-account N --container N --blob PATH --sha256 HEX \\
  --commit SHA --version X.Y.Z --build-id ID --client-id GUID" >&2
  exit 2
}

ACCOUNT="" CONTAINER="" BLOB="" SHA256="" COMMIT="" VERSION="" BUILD_ID="" CLIENT_ID=""
while [ $# -gt 0 ]; do
  [ $# -ge 2 ] || usage
  case "$1" in
    --storage-account) ACCOUNT="$2" ;;
    --container)       CONTAINER="$2" ;;
    --blob)            BLOB="$2" ;;
    --sha256)          SHA256="$2" ;;
    --commit)          COMMIT="$2" ;;
    --version)         VERSION="$2" ;;
    --build-id)        BUILD_ID="$2" ;;
    --client-id)       CLIENT_ID="$2" ;;
    *) usage ;;
  esac
  shift 2
done
for v in ACCOUNT CONTAINER BLOB SHA256 COMMIT VERSION BUILD_ID CLIENT_ID; do
  [ -n "${!v}" ] || usage
done
[[ $SHA256 =~ ^[0-9a-f]{64}$ ]] || { echo "Invalid SHA256" >&2; exit 2; }
[[ $COMMIT =~ ^[0-9a-f]{7,40}$ ]] || { echo "Invalid commit" >&2; exit 2; }
[[ $VERSION =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "Invalid version" >&2; exit 2; }
[[ $BUILD_ID =~ ^[A-Za-z0-9._-]+$ ]] || { echo "Invalid build id" >&2; exit 2; }

RELEASE_NAME="${VERSION}-${COMMIT:0:12}-${BUILD_ID}"
RELEASE_DIR="$WEB_ROOT/releases/$RELEASE_NAME"
CURRENT="$WEB_ROOT/current"
CANDIDATE="$WEB_ROOT/candidate"

mkdir -p "$WEB_ROOT/releases" "$STATE_DIR" "$LOG_DIR" "$METRICS_DIR"
exec 9>"$STATE_DIR/deploy.lock"
flock -w 600 9 || { echo "Another deployment holds the lock" >&2; exit 1; }

WORK="$(mktemp -d)"
export AZURE_CONFIG_DIR="$WORK/azure"
PREVIOUS="$(readlink -f "$CURRENT" 2>/dev/null || true)"
SWITCHED=0
DONE=0
STEP="start"

now() { date -u +%Y-%m-%dT%H:%M:%SZ; }

log_event() { # status detail
  local current
  current="$(basename "$(readlink -f "$CURRENT" 2>/dev/null || echo none)")"
  printf '{"time_utc":"%s","build_id":"%s","commit":"%s","version":"%s","status":"%s","previous_release":"%s","current_release":"%s","detail":"%s"}\n' \
    "$(now)" "$BUILD_ID" "$COMMIT" "$VERSION" "$1" \
    "$(basename "${PREVIOUS:-none}")" "$current" "$2" | tee -a "$LOG_DIR/deployments.log"
}

record_metric() { # status
  local events="$STATE_DIR/release-events.tsv" tmp="$METRICS_DIR/.printdesk.prom.tmp"
  printf '%s\t%s\t%s\t%s\t%s\n' "$(date +%s%3N)" "$BUILD_ID" "$VERSION" "${COMMIT:0:12}" "$1" >> "$events"
  {
    echo '# HELP printdesk_release_event_timestamp_ms Unix time in ms of a release event.'
    echo '# TYPE printdesk_release_event_timestamp_ms gauge'
    tail -n 30 "$events" | awk -F'\t' '{printf "printdesk_release_event_timestamp_ms{build_id=\"%s\",version=\"%s\",commit=\"%s\",status=\"%s\"} %s\n",$2,$3,$4,$5,$1}'
  } > "$tmp"
  chmod 0644 "$tmp"
  mv -f "$tmp" "$METRICS_DIR/printdesk.prom"
}

atomic_link() { # target link
  ln -sfn "$1" "$2.tmp"
  mv -Tf "$2.tmp" "$2"
}

check_http() { # base-url version commit
  local base="$1" path
  for path in / /app.js /logic.js /styles.css /health.json /version.json; do
    curl -fsS --max-time 5 --retry 3 --retry-delay 1 --retry-connrefused -o /dev/null "$base$path" \
      || { echo "HTTP check failed: $base$path" >&2; return 1; }
  done
  curl -fsS --max-time 5 "$base/health.json" \
    | python3 -c 'import json,sys; sys.exit(0 if json.load(sys.stdin).get("status")=="ok" else 1)' || return 1
  curl -fsS --max-time 5 "$base/version.json" \
    | python3 -c 'import json,sys; v=json.load(sys.stdin); sys.exit(0 if v.get("version")==sys.argv[1] and v.get("commit")==sys.argv[2] else 1)' "$2" "$3" \
    || { echo "version.json does not match expected version/commit" >&2; return 1; }
}

finish() {
  local rc=$?
  set +e
  if [ "$DONE" -ne 1 ]; then
    if [ "$SWITCHED" -eq 1 ] && [ -n "$PREVIOUS" ]; then
      atomic_link "$PREVIOUS" "$CURRENT"
      rm -rf "$RELEASE_DIR"
      if curl -fsS --max-time 5 --retry 3 --retry-delay 1 -o /dev/null "$LIVE_URL/"; then
        log_event "rolled_back" "failed at $STEP; previous release restored"
        record_metric "rolled_back"
      else
        log_event "rollback_failed" "failed at $STEP; previous release not answering"
        record_metric "rollback_failed"
      fi
    else
      log_event "failed" "failed at $STEP; live release unchanged"
      record_metric "failed"
      [ "$(readlink -f "$CURRENT")" != "$RELEASE_DIR" ] && [ "$STEP" != "preflight" ] && rm -rf "$RELEASE_DIR"
    fi
    echo "PRINTDESK_RESULT=FAILURE commit=$COMMIT step=$STEP"
  fi
  rm -rf "$WORK" "$CANDIDATE"
  exit "$rc"
}
trap finish EXIT

STEP="preflight"
log_event "started" "deploying $RELEASE_NAME"
[ ! -e "$RELEASE_DIR" ] || { echo "Release already exists: $RELEASE_NAME" >&2; exit 1; }

STEP="identity-login"
az login --identity --client-id "$CLIENT_ID" --allow-no-subscriptions --output none

STEP="download"
az storage blob download --auth-mode login --account-name "$ACCOUNT" \
  --container-name "$CONTAINER" --name "$BLOB" --file "$WORK/release.zip" \
  --no-progress --output none

STEP="checksum"
echo "$SHA256  $WORK/release.zip" | sha256sum -c -

STEP="extract"
mkdir "$RELEASE_DIR"
unzip -q "$WORK/release.zip" -d "$RELEASE_DIR"
chmod -R u=rwX,go=rX "$RELEASE_DIR"

STEP="file-checks"
for f in index.html app.js logic.js styles.css health.json version.json; do
  [ -s "$RELEASE_DIR/$f" ] || { echo "Missing asset: $f" >&2; exit 1; }
done

STEP="candidate-http-checks"
atomic_link "$RELEASE_DIR" "$CANDIDATE"
check_http "$CANDIDATE_URL" "$VERSION" "$COMMIT"

STEP="switch"
SWITCHED=1
atomic_link "$RELEASE_DIR" "$CURRENT"

STEP="post-switch-checks"
check_http "$LIVE_URL" "$VERSION" "$COMMIT"
if [ "${SIMULATE_POST_SWITCH_FAILURE:-false}" = "true" ]; then
  echo "Rollback rehearsal: simulated post-switch failure" >&2
  exit 1
fi

DONE=1
if [ -n "$PREVIOUS" ]; then echo "$PREVIOUS" > "$STATE_DIR/previous-release"; fi
printf 'ACCOUNT=%q\nCONTAINER=%q\nBLOB=%q\nSHA256=%q\nCOMMIT=%q\nVERSION=%q\nCLIENT_ID=%q\n' \
  "$ACCOUNT" "$CONTAINER" "$BLOB" "$SHA256" "$COMMIT" "$VERSION" "$CLIENT_ID" > "$STATE_DIR/last-deploy.env"
log_event "success" "release verified"
record_metric "success"

# Prune old releases, never the current or last-known-good one.
find "$WEB_ROOT/releases" -mindepth 1 -maxdepth 1 -type d ! -name bootstrap -printf '%T@ %p\n' \
  | sort -rn | tail -n +$((KEEP_RELEASES + 1)) | cut -d' ' -f2- \
  | while read -r old; do
      [ "$old" = "$RELEASE_DIR" ] || [ "$old" = "$PREVIOUS" ] || rm -rf "$old"
    done

echo "PRINTDESK_RESULT=SUCCESS commit=$COMMIT version=$VERSION release=$RELEASE_NAME"
