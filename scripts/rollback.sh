#!/usr/bin/env bash
# Manual rollback on the VM (root).
#   rollback.sh                     -> restore the recorded last-known-good release
#   rollback.sh --to RELEASE_NAME   -> restore a specific retained release
#   rollback.sh --list              -> list retained releases
#   rollback.sh --storage-account ... (all deploy.sh options)
#       -> re-fetch an older Blob release with the managed identity; deploy.sh
#          performs the az login, --auth-mode login download and SHA256 check.
set -euo pipefail
export HOME="${HOME:-/root}"

WEB_ROOT="${PRINTDESK_WEB_ROOT:-/var/www/printdesk}"
STATE_DIR="${PRINTDESK_STATE_DIR:-/var/lib/printdesk}"
LOG_DIR="${PRINTDESK_LOG_DIR:-/var/log/printdesk}"
LIVE_URL="${PRINTDESK_LIVE_URL:-http://127.0.0.1:80}"
CURRENT="$WEB_ROOT/current"

case "${1:-}" in
  --storage-account) exec "$(dirname "$0")/deploy.sh" "$@" ;;
  --list)
    ls -1t "$WEB_ROOT/releases"
    echo "current -> $(basename "$(readlink -f "$CURRENT")")"
    exit 0 ;;
  --to) TARGET="$WEB_ROOT/releases/$(basename "${2:?release name required}")" ;;
  "") TARGET="$(cat "$STATE_DIR/previous-release")" ;;
  *) echo "Unknown option: $1" >&2; exit 2 ;;
esac

exec 9>"$STATE_DIR/deploy.lock"
flock -w 600 9
[ -s "$TARGET/index.html" ] || { echo "No such release: $TARGET" >&2; exit 1; }
FROM="$(readlink -f "$CURRENT")"
[ "$FROM" != "$TARGET" ] || { echo "Already on $(basename "$TARGET")"; exit 0; }

switch() { ln -sfn "$1" "$CURRENT.tmp"; mv -Tf "$CURRENT.tmp" "$CURRENT"; }
log() {
  printf '{"time_utc":"%s","status":"%s","previous_release":"%s","current_release":"%s","detail":"manual rollback"}\n' \
    "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$1" "$(basename "$FROM")" "$(basename "$(readlink -f "$CURRENT")")" \
    | tee -a "$LOG_DIR/deployments.log"
}

switch "$TARGET"
if curl -fsS --max-time 5 --retry 3 -o /dev/null "$LIVE_URL/" \
   && curl -fsS --max-time 5 "$LIVE_URL/version.json"; then
  echo
  echo "$FROM" > "$STATE_DIR/previous-release"
  log manual_rollback_success
else
  switch "$FROM"
  log manual_rollback_failed
  exit 1
fi
