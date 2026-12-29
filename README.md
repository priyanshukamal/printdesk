# PrintDesk: Azure End-to-End Capstone

Static campus print-job register, deployed to one Ubuntu VM with Terraform, Ansible,
GitHub Actions (OIDC) and self-hosted Prometheus/Grafana. Synthetic training data only.

## Layout
| Path | Purpose |
|---|---|
| `site/`, `tests/` | Application and Node unit tests (V1 as supplied) |
| `v2_patch/` | V2 files, applied on `feature/print-mode-v2` |
| `terraform/` | Network, NSG, public IP and VM inside the existing team RG |
| `ansible/` | Idempotent VM configuration |
| `monitoring/` | Prometheus, Blackbox, alerts, Grafana provisioning and dashboard |
| `.github/workflows/ci-cd.yml` | PR checks, packaging, OIDC deployment |
| `scripts/` | package, smoke test, deploy, rollback, remote run, drills |
| `docs/` | Diagram, evidence checklist, runbook |

## Run locally
```bash
node --test tests/logic.test.js
python3 -m http.server 8000 --bind 127.0.0.1 --directory site
```

## Release flow
PR: tests, syntax, ShellCheck, smoke test, package (`contents: read`, no Azure token).
Push to `main`: package, then OIDC login, upload to private Blob, Azure Run Command.
On the VM: managed-identity download, SHA256, versioned directory, checks on `:8081`,
atomic symlink switch, checks on `:80`, automatic restore on failure.
Logs: `/var/log/printdesk/deployments.log`. Releases: `/var/www/printdesk/releases`.

| GitHub setting | Kind |
|---|---|
| `AZURE_CLIENT_ID`, `AZURE_TENANT_ID`, `AZURE_SUBSCRIPTION_ID` | secrets |
| `AZURE_RESOURCE_GROUP`, `AZURE_VM_NAME`, `STORAGE_ACCOUNT`, `STORAGE_CONTAINER`, `RUNTIME_UAMI_CLIENT_ID` | variables |

## Terraform state
Local `terraform/terraform.tfstate` on the operator machine (git-ignored) unless the
trainer supplies a remote backend; see `terraform/backend.tf`. Commit
`terraform/.terraform.lock.hcl` after the first `terraform init`.

## Pinned versions
Prometheus 3.5.0, Blackbox Exporter 0.28.0, Node Exporter 1.10.2 (SHA256 checked).
Nginx, Azure CLI, unzip and Grafana OSS come from apt; the installed versions are
recorded on the VM in `/opt/printdesk/versions.txt`.

## SLI, SLO and error budget
- **SLI** = successful probes / observed probes.
- **SLO** = 99% (demo). **Error budget** = 1% of observed probes.
- At 15 s intervals, 1 hour has 240 samples, so about 2 failures exhaust the budget.
- Always report the sample count. Missing samples are *unknown*, not success or failure.

## Alerts
Probe failure (1 min), latency over 500 ms (2 min), no probe data, exporter down.
States show in Prometheus (`:9090/alerts` through the tunnel) and the Grafana dashboard.
No notification destination is configured (no Alertmanager).

## Release annotations
`deploy.sh` writes release events to the Node Exporter textfile collector; Grafana
reads them from Prometheus, so no Grafana API token is needed. Manual `rollback.sh`
is logged but does not add an annotation.

## Co-located blind spot
Monitoring shares the VM with the application. A VM outage silences both, so use Azure
Portal **VM Availability** metrics or an approved external probe. Loopback probes do
not measure internet availability.

## Security
NSG allows SSH from the team CIDR only; everything else inbound is denied. Web and
monitoring ports bind to `127.0.0.1`. No keys, SAS tokens or secrets in Git. No role
assignments or identities are created by this repository. Run Command executes as
root, so protect `main` and review workflow changes.

## Known limits
Single VM (no HA or TLS); browser `localStorage` is per origin and is not a shared
system; no server-side print transactions exist, so none are reported.

## Cost and teardown
Main costs: VM hours, OS disk, Standard public IP, Blob storage. Record an Azure
Pricing Calculator estimate. `az vm deallocate` stops compute charges (disk and IP
still bill). After trainer approval and evidence export:
```bash
cd terraform && terraform plan -destroy -out=destroy.tfplan && terraform apply destroy.tfplan
```
Terraform removes only what it created; the RG, identities, roles and storage remain.
