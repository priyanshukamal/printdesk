#!/usr/bin/env bash
# Controlled SRE drills, run on the VM with sudo. Get trainer approval first.
set -euo pipefail
DROPIN=/etc/nginx/printdesk-drill.d/latency.conf
STATE_DIR=/var/lib/printdesk
ts() { date -u +%Y-%m-%dT%H:%M:%SZ; }
mark() { echo "$(ts) $1" | tee -a /var/log/printdesk/incident.log; }

case "${1:-}" in
  outage-start)  mark "OUTAGE START: stopping nginx"; systemctl stop nginx ;;
  outage-stop)   systemctl start nginx; mark "MITIGATION: nginx started" ;;
  latency-on)
    echo 'limit_rate 1600;' > "$DROPIN"
    nginx -t && systemctl reload nginx
    mark "LATENCY DRILL START" ;;
  latency-off)
    rm -f "$DROPIN"
    nginx -t && systemctl reload nginx
    mark "LATENCY DRILL STOP" ;;
  traffic)
    for _ in $(seq 1 100); do curl -s -o /dev/null http://127.0.0.1/; sleep 0.2; done
    curl -s -o /dev/null http://127.0.0.1/does-not-exist || true
    mark "Generated 101 bounded requests (one expected 404)" ;;
  rehearse-rollback)
    # shellcheck disable=SC1091
    . "$STATE_DIR/last-deploy.env"
    mark "ROLLBACK REHEARSAL: redeploying current package with a simulated failure"
    if SIMULATE_POST_SWITCH_FAILURE=true /opt/printdesk/bin/deploy.sh \
      --storage-account "$ACCOUNT" --container "$CONTAINER" --blob "$BLOB" \
      --sha256 "$SHA256" --commit "$COMMIT" --version "$VERSION" \
      --build-id "rehearsal-$(date +%s)" --client-id "$CLIENT_ID"; then
      echo "UNEXPECTED SUCCESS" >&2
      exit 1
    fi
    mark "Rehearsal failed as designed; check rolled_back above" ;;
  *) echo "Usage: drill.sh outage-start|outage-stop|latency-on|latency-off|traffic|rehearse-rollback" >&2; exit 2 ;;
esac
