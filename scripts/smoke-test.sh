#!/usr/bin/env bash
# Local HTTP smoke test of a web root. Usage: smoke-test.sh [site-dir] [port]
set -euo pipefail
SITE="${1:-site}"
PORT="${2:-8765}"

python3 -m http.server "$PORT" --bind 127.0.0.1 --directory "$SITE" >/dev/null 2>&1 &
SERVER=$!
trap 'kill "$SERVER" 2>/dev/null || true' EXIT

BASE="http://127.0.0.1:$PORT"
curl -fsS --retry 20 --retry-connrefused --retry-delay 1 -o /dev/null "$BASE/"

for path in / /index.html /app.js /logic.js /styles.css /health.json /version.json; do
  code=$(curl -sS -o /dev/null -w '%{http_code}' "$BASE$path")
  echo "GET $path -> $code"
  [ "$code" = "200" ] || { echo "Smoke test failed for $path" >&2; exit 1; }
done

curl -fsS "$BASE/" | grep -q 'PrintDesk'
curl -fsS "$BASE/health.json" | python3 -c 'import json,sys; assert json.load(sys.stdin)["status"]=="ok"'
curl -fsS "$BASE/version.json" | python3 -c 'import json,sys; v=json.load(sys.stdin); assert v["version"] and v["commit"]; print("version", v["version"], "commit", v["commit"])'
echo "Smoke test passed"
