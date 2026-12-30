#!/usr/bin/env bash
# Release the latest main build from this machine: Blob upload + Run Command.
# The VM downloads with its managed identity. Used until GitHub OIDC is set up.
set -euo pipefail
cd "$(dirname "$0")/.."
export AZURE_RESOURCE_GROUP=RG-Birlasoft39 AZURE_VM_NAME=priyanshu-printdesk-vm
export STORAGE_ACCOUNT=stpriyanshubl39 STORAGE_CONTAINER=deployments
export RUNTIME_UAMI_CLIENT_ID=7a88dea2-2bfc-4db9-a4e9-3b54e163febc

RUN="$(gh run list --workflow ci-cd --branch main --event push --limit 1 \
  --json databaseId --jq '.[0].databaseId')"
[ -n "$RUN" ] || { echo "No run on main yet" >&2; exit 1; }
COMMIT="$(gh run view "$RUN" --json headSha --jq .headSha)"

rm -rf dist
gh run download "$RUN" --name "printdesk-$COMMIT" --dir dist
(cd dist && sha256sum -c ./*.sha256)
ZIP="$(cd dist && ls ./*.zip)"
ZIP="${ZIP#./}"
read -r VERSION BUILD_ID < <(unzip -p "dist/$ZIP" version.json \
  | python3 -c 'import json,sys; v=json.load(sys.stdin); print(v["version"], v["buildId"])')

for f in "$ZIP" "$ZIP.sha256"; do
  az storage blob upload --auth-mode login --account-name "$STORAGE_ACCOUNT" \
    --container-name "$STORAGE_CONTAINER" --name "releases/$COMMIT/$f" \
    --file "dist/$f" --overwrite true --no-progress --output none
  echo "Uploaded releases/$COMMIT/$f"
done

SHA256="$(cut -d' ' -f1 "dist/$ZIP.sha256")"
export COMMIT VERSION BUILD_ID SHA256 BLOB="releases/$COMMIT/$ZIP"
echo "Run $RUN, version $VERSION, build $BUILD_ID"
bash scripts/run-remote.sh
