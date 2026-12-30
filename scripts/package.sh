#!/usr/bin/env bash
# Stamp version.json and ZIP only the contents of site/.
# Usage: package.sh <commit-sha> <build-id>    Output: dist/
set -euo pipefail
COMMIT="${1:?commit sha required}"
BUILD_ID="${2:?build id required}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DIST="$ROOT/dist"
STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT

cp -R "$ROOT/site/." "$STAGE/"
VERSION="$(python3 - "$STAGE/version.json" "$COMMIT" "$BUILD_ID" <<'PY'
import json, re, sys
path, commit, build = sys.argv[1:]
with open(path, encoding="utf-8") as f:
    version = json.load(f)["version"]
if not re.fullmatch(r"\d+\.\d+\.\d+", version):
    sys.exit("site/version.json: version must be MAJOR.MINOR.PATCH")
with open(path, "w", encoding="utf-8") as f:
    json.dump({"version": version, "commit": commit, "buildId": build}, f)
print(version)
PY
)"

mkdir -p "$DIST"
NAME="printdesk-${VERSION}-${COMMIT:0:12}-${BUILD_ID}.zip"
( cd "$STAGE" && zip -qr "$DIST/$NAME" . )
( cd "$DIST" && sha256sum "$NAME" > "$NAME.sha256" )

printf 'VERSION=%s\nPACKAGE=%s\nSHA256=%s\n' \
  "$VERSION" "$NAME" "$(cut -d' ' -f1 "$DIST/$NAME.sha256")" > "$DIST/release.env"
cat "$DIST/release.env"
