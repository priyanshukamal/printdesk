# Runbook

Replace every `<PLACEHOLDER>`. Screenshots: show the date/time and hide tokens and passwords.

## A. Local V1

**1. [LOCAL UBUNTU TERMINAL]** Install tools
```bash
sudo apt update && sudo apt install -y git gh unzip zip curl python3 ansible shellcheck wget gnupg
sudo snap install node --classic --channel=22
curl -sL https://aka.ms/InstallAzureCLIDeb | sudo bash
wget -qO- https://apt.releases.hashicorp.com/gpg | sudo gpg --dearmor -o /usr/share/keyrings/hashicorp.gpg
echo "deb [signed-by=/usr/share/keyrings/hashicorp.gpg] https://apt.releases.hashicorp.com $(. /etc/os-release && echo $VERSION_CODENAME) main" | sudo tee /etc/apt/sources.list.d/hashicorp.list
sudo apt update && sudo apt install -y terraform
```

**2. [LOCAL UBUNTU TERMINAL]** Unpack and test
```bash
mkdir -p ~/capstone && unzip ~/Downloads/printdesk-capstone.zip -d ~/capstone
cd ~/capstone/printdesk
python3 --version; node --version
node --test tests/logic.test.js
```
**SS-1:** versions and `pass 7`, `fail 0`.

**3. [LOCAL UBUNTU TERMINAL]** Start the app, then open http://127.0.0.1:8000/ in a browser
```bash
python3 -m http.server 8000 --bind 127.0.0.1 --directory site
```
Register PD-101 (Training notes, 25). Try `pd-101` again.
**SS-2:** duplicate rejection message and PD-101 in the queue.

Register PD-102 (Assignment, 10), complete PD-101, try PD-101 again, try pages 0 and 501, filter, refresh. Open `/health.json` and `/version.json`.
**SS-3:** after refresh: total pages 35, PD-101 Completed; both JSON pages in tabs. Stop with Ctrl+C.

## B. Repository

**4. [GITHUB UI]** Create (or open) the trainer-approved **private** repository, empty.

**5. [LOCAL UBUNTU TERMINAL]** Commit only the starter first
```bash
cd ~/capstone/printdesk
gh auth login
gh auth refresh -h github.com -s workflow
gh auth setup-git
git init -b main
git add .gitignore .gitattributes site tests
git commit -m "PrintDesk V1 starter"
git remote add origin <GITHUB_REPO_URL>
git push -u origin main
```

## C. Azure infrastructure

**6. [LOCAL UBUNTU TERMINAL]** Sign in, create the key, fill values
```bash
az login
az account set --subscription <TRAINER_SUBSCRIPTION_ID>
ssh-keygen -t rsa -b 4096 -f ~/.ssh/printdesk_rsa -C printdesk
curl -4 -s https://ifconfig.me; echo
cd ~/capstone/printdesk/terraform
cp terraform.tfvars.example terraform.tfvars
nano terraform.tfvars
```
Use your public IP followed by `/32` for `ssh_source_cidr`.

**7. [LOCAL UBUNTU TERMINAL]** Plan
```bash
mkdir -p ~/printdesk-evidence
terraform fmt -check
terraform init
terraform validate
terraform plan -out=tfplan
terraform show -no-color tfplan > ~/printdesk-evidence/plan.txt
```
**SS-4:** `validate` success, plan summary (resources to add, 0 to destroy), only your RG; a teammate has read `plan.txt`.

> **PAUSE: APPROVAL REQUIRED.** Do not apply until the plan is peer reviewed and the trainer/cost approval is given.

**8. [LOCAL UBUNTU TERMINAL]**
```bash
terraform apply tfplan
terraform plan
terraform output
```
**SS-5:** the second plan says `No changes`.

**9. [AZURE PORTAL]** Resource group > your RG.
**SS-6:** VNet, NSG, NIC, public IP, VM, OS disk, with the VM Tags visible.
**SS-7:** NSG inbound rules (SSH from your CIDR, deny rule); VM > Identity > User assigned showing only the runtime identity; your Pricing Calculator estimate.

> **PAUSE: TRAINER HANDOFF.** Send this exact value to the trainer and wait for confirmation that the pipeline identity is authorized on the VM and Blob container and the runtime identity can read the container.
```bash
terraform output -raw vm_resource_id; echo
```

## D. Configure the VM

**10. [LOCAL UBUNTU TERMINAL]**
```bash
cd ~/capstone/printdesk/ansible
cp inventory.ini.example inventory.ini
sed -i "s/<VM_PUBLIC_IP>/$(terraform -chdir=../terraform output -raw public_ip_address)/" inventory.ini
ssh -i ~/.ssh/printdesk_rsa azureuser@$(terraform -chdir=../terraform output -raw public_ip_address) 'cloud-init status --wait'
ansible-playbook playbook.yml
ansible-playbook playbook.yml
```
**SS-8:** second run recap with `failed=0` and `changed=0` (a single apt cache refresh is acceptable; explain it).

**11. [AZURE VM SSH SHELL]** (`ssh -i ~/.ssh/printdesk_rsa azureuser@<VM_IP>`)
```bash
cat /opt/printdesk/versions.txt
systemctl is-active nginx prometheus blackbox_exporter node_exporter grafana-server
sudo ss -ltnp
```
**SS-9:** versions, five `active`, web/monitoring ports on `127.0.0.1` only.

## E. V1 pipeline

**12. [GITHUB UI]** Settings > Secrets and variables > Actions.
Secrets: `AZURE_CLIENT_ID` (pipeline identity, not the VM one), `AZURE_TENANT_ID`, `AZURE_SUBSCRIPTION_ID`.
Variables: `AZURE_RESOURCE_GROUP`, `AZURE_VM_NAME` (`printdesk-vm`), `STORAGE_ACCOUNT`, `STORAGE_CONTAINER`, `RUNTIME_UAMI_CLIENT_ID`.

**13. [LOCAL UBUNTU TERMINAL]**
```bash
cd ~/capstone/printdesk
git checkout -b feature/platform
git add -A
git status
```
Confirm `terraform/.terraform.lock.hcl` is listed and no `tfvars`, state, plan, `inventory.ini` or key is.
```bash
git commit -m "Add IaC, configuration, pipeline and monitoring"
git push -u origin feature/platform
gh pr create --base main --fill
```

**14. [GITHUB UI]** Settings > Branches (or Rules): protect `main`: require a pull request, 1 approval, status check `validate`, block force pushes, no bypass. (Private repos need a plan that supports protection; ask the trainer if it is unavailable.)
**SS-10:** secret and variable **names**, and the protection rule.
**SS-11:** PR with `validate` and `package` green, `deploy` skipped, teammate approval.

**15. [GITHUB UI]** Merge the PR. Open Actions > the `main` run.
**SS-12:** all three jobs green, run ID in the URL, commit SHA, artifact (note its ID from the artifact URL).
**SS-13:** [AZURE PORTAL] container `releases/<sha>/` ZIP and `.sha256`, plus the deploy log showing `checksum OK`, `"status":"success"` and `PRINTDESK_RESULT=SUCCESS`. If your role cannot list blobs in the portal, use the workflow upload log.

**16. [LOCAL UBUNTU TERMINAL]** Keep this tunnel open
```bash
ssh -N -i ~/.ssh/printdesk_rsa -L 127.0.0.1:8080:127.0.0.1:80 -L 127.0.0.1:3000:127.0.0.1:3000 -L 127.0.0.1:9090:127.0.0.1:9090 azureuser@<VM_IP>
```
Open http://127.0.0.1:8080/. Register PD-101 and PD-102 as before, complete PD-101, refresh. **Keep this browser profile**: these records prove V2 compatibility.
**SS-14:** release `1.0.0 / <sha>`, both records, address bar.

## F. Monitoring

**17. [AZURE VM SSH SHELL]**
```bash
sudo /opt/printdesk/bin/drill.sh traffic
sudo tail -n 20 /var/log/nginx/printdesk.access.log
sudo tail -n 20 /var/log/nginx/printdesk.error.log
```
Wait 15 minutes. Open http://127.0.0.1:3000/ (`admin` / `admin`, set a new password immediately) > Dashboards > PrintDesk > PrintDesk SRE.
**SS-15:** probe, availability, latency, status, CPU/memory/disk, SLI, budget, sample count, V1 annotation and blind-spot note; plus [AZURE PORTAL] VM > Metrics (CPU and VM Availability). Include the access log lines.

## G. Incident drill

> **PAUSE: TRAINER APPROVAL REQUIRED** before stopping Nginx. Only your own VM.

**18. [AZURE VM SSH SHELL]**
```bash
sudo /opt/printdesk/bin/drill.sh outage-start
```
Watch http://127.0.0.1:9090/alerts: Pending, then Firing after about 1 minute.
**SS-16:** `PrintDeskProbeFailed` in Pending and Firing (two captures) with the dashboard showing FAILING.

```bash
systemctl status nginx --no-pager
journalctl -u nginx -n 20 --no-pager
sudo /opt/printdesk/bin/drill.sh outage-stop
curl -I http://127.0.0.1/
cat /var/log/printdesk/incident.log
```
**SS-17:** alert inactive, state-history bar ended, incident log with UTC times. Fill the timeline.

Latency alert (also with approval); wait 3 minutes between the commands and capture it firing with SS-16, resolved with SS-17:
```bash
sudo /opt/printdesk/bin/drill.sh latency-on
sleep 180
sudo /opt/printdesk/bin/drill.sh latency-off
```

## H. Version 2

**19. [LOCAL UBUNTU TERMINAL]** Feature branch with one deliberate failure
```bash
cd ~/capstone/printdesk
git checkout main && git pull
git checkout -b feature/print-mode-v2
bash v2_patch/apply.sh
cat >> tests/logic.test.js <<'T'
// INTENTIONAL-FAILURE demo: remove these two lines to fix CI
test('demo: 25 Colour pages cost INR 999',()=>{assert.equal(P.pricing({printMode:'Colour',pages:25}).charge,999);});
T
node --test tests/logic.test.js
git add site tests && git commit -m "V2 print mode with intentional failing test"
git push -u origin feature/print-mode-v2
gh pr create --base main --fill
```
**SS-18:** [GITHUB UI] red `validate` showing `999` vs `200`, merge blocked.

**20. [LOCAL UBUNTU TERMINAL]** Fix
```bash
sed -i '/INTENTIONAL-FAILURE/,+1d' tests/logic.test.js
node --test tests/logic.test.js
git commit -am "Remove intentional failing test"
git push
```
**[GITHUB UI]** Wait for green, get a teammate's approval, merge.

**21. [LOCAL UBUNTU TERMINAL + browser]** Reopen the tunnel from step 16 if closed; use the same browser and hard refresh (Ctrl+Shift+R).
Old records must show `Not priced`. Register PD-201, 25 pages, Colour (INR 200) and PD-202, 25 pages, Monochrome (INR 50). Submit with no mode (blocked). In DevTools Console:
```js
PrintDesk.register([], {job:'PD-999', category:'Other', pages:1, printMode:'Duplex'}, 'x')
```
It must throw `Select a print mode`.
**SS-19:** green V2 run; app showing `2.0.0 / <sha>`, old and new records, console error; dashboard with both annotations over before and after windows.

## I. Rollback rehearsal

**22. [AZURE VM SSH SHELL]**
```bash
sudo /opt/printdesk/bin/drill.sh rehearse-rollback
curl -s http://127.0.0.1/version.json; echo
sudo tail -n 4 /var/log/printdesk/deployments.log
```
**SS-20:** `rolled_back` entry with previous/current release, version still 2.0.0, and the Release history panel.

Optional manual rollback, then return:
```bash
sudo /opt/printdesk/bin/rollback.sh --list
sudo /opt/printdesk/bin/rollback.sh
sudo /opt/printdesk/bin/rollback.sh
```

## J. Finish

**23. [LOCAL UBUNTU TERMINAL]** Export the dashboard JSON and evidence; commit through a PR (check screenshots for secrets). Merging redeploys, which is expected.

> **PAUSE: DESTROY APPROVAL.** Only after the live defence and trainer approval. Export logs first.

**24. [LOCAL UBUNTU TERMINAL]**
```bash
cd ~/capstone/printdesk/terraform
terraform plan -destroy -out=destroy.tfplan
terraform apply destroy.tfplan
terraform state list
```
Keep a capture of the destroy summary and the empty state list as cleanup evidence. Tell the trainer so they can remove their role assignments.

## Troubleshooting
| Symptom | Check |
|---|---|
| OIDC `AADSTS700213` / no matching federated identity | Trainer federation subject must match `repo:<org>/<repo>:ref:refs/heads/main`. If it uses an environment, add `environment: <name>` to the deploy job. |
| Blob upload or download 403 | Role assignment missing or still propagating; ask the trainer. |
| Run Command `AuthorizationFailed` | VM resource ID handoff not complete. |
| `Identity not found` on VM | Runtime client ID wrong or identity not attached. |
| SSH timeout | Your public IP changed: update `ssh_source_cidr`, plan, apply. |
| `apply` rejects VM size/region | Use the trainer-approved x86_64 SKU and region. |
