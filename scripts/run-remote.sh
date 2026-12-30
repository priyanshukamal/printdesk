#!/usr/bin/env bash
# Runner side: ship deploy.sh/rollback.sh to the VM through Azure Run Command,
# execute the deployment and FAIL unless the VM reports success.
# Required env: AZURE_RESOURCE_GROUP AZURE_VM_NAME STORAGE_ACCOUNT STORAGE_CONTAINER
#               RUNTIME_UAMI_CLIENT_ID BLOB SHA256 COMMIT VERSION BUILD_ID
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"

for v in AZURE_RESOURCE_GROUP AZURE_VM_NAME STORAGE_ACCOUNT STORAGE_CONTAINER \
         RUNTIME_UAMI_CLIENT_ID BLOB SHA256 COMMIT VERSION BUILD_ID; do
  [ -n "${!v:-}" ] || { echo "::error::Missing required value $v"; exit 1; }
  # Values are embedded in a remote shell script, so allow safe characters only.
  [[ ${!v} =~ ^[A-Za-z0-9._/()-]+$ ]] || { echo "::error::Unsafe characters in $v"; exit 1; }
done

REMOTE="$(mktemp)"
trap 'rm -f "$REMOTE"' EXIT
{
  echo 'set -eu'
  echo 'install -d -m 0755 /opt/printdesk/bin'
  for s in deploy.sh rollback.sh; do
    echo "echo '$(base64 -w0 "$HERE/$s")' | base64 -d > /opt/printdesk/bin/$s"
    echo "chmod 0755 /opt/printdesk/bin/$s"
  done
  echo "/opt/printdesk/bin/deploy.sh --storage-account '$STORAGE_ACCOUNT' --container '$STORAGE_CONTAINER' --blob '$BLOB' --sha256 '$SHA256' --commit '$COMMIT' --version '$VERSION' --build-id '$BUILD_ID' --client-id '$RUNTIME_UAMI_CLIENT_ID'"
} > "$REMOTE"

# az exits 0 even when the script fails on the VM, so inspect the message.
OUTPUT="$(az vm run-command invoke \
  --resource-group "$AZURE_RESOURCE_GROUP" --name "$AZURE_VM_NAME" \
  --command-id RunShellScript --scripts @"$REMOTE" \
  --query 'value[0].message' --output tsv)"
printf '%s\n' "$OUTPUT" | tee deploy-output.log

if ! grep -q "^PRINTDESK_RESULT=SUCCESS commit=$COMMIT " deploy-output.log; then
  echo "::error::Deployment checks failed on the VM. See deploy-output.log."
  exit 1
fi
echo "VM verified release $VERSION ($COMMIT)"
