# RoomWise - implementation runbook

Use this as the execution order. Run commands from the private control VM unless a step explicitly says "on the VM". Never invent trainer-assigned values or place credentials in Git.

## 0. Understand the target before changing Azure

RoomWise is a static HTML/CSS/JavaScript application. The browser stores demonstration reservations under the existing localStorage key roomwise-reservations-v1. It is not a shared booking database; local and cloud browser origins do not share records. Docker is optional in the brief and is not part of this baseline.

The application path is: browser -> SSH local tunnel -> Nginx on 127.0.0.1:80 -> active versioned release directory.

The monitoring path is: Blackbox Exporter probes Nginx, Node Exporter exposes host metrics, Prometheus scrapes both, Grafana OSS reads Prometheus. These services listen only on loopback.

Terraform uses the existing RG-Birlasoft17 resource group and creates the RoomWise VNet, subnet, NSG, standard public IP, NIC, user-assigned managed identity and Ubuntu VM in Central India (centralindia). It does not create or delete the resource group, Blob storage, GitHub OIDC application, federated credential or role assignments.

Terraform creates and attaches the VM managed identity. The trainer grants that identity Blob read access after the identity principal ID is available. The trainer continues to own GitHub OIDC federation and the GitHub deployment identity's permissions.

## 1. Confirm trainer-controlled values first

Confirm the following before running Terraform:

- The assigned Azure subscription ID and permission to use the existing resource group RG-Birlasoft17.
- Approval to create a user-assigned managed identity in RG-Birlasoft17 and attach it to the RoomWise VM.
- Confirmation that Standard_B2ls_v2 is available with sufficient quota in Central India, and StandardSSD_LRS disk support.
- Confirmation that the reference VNet 10.10.0.0/16 and subnet 10.10.1.0/24 do not overlap existing/peered lab routes, plus your narrowest approved SSH source CIDR.
- The private Blob storage account and container.
- The trainer-created GitHub OIDC app/client ID, tenant ID, immutable subject configuration and audience.
- GitHub deployment identity permissions for Blob upload and Run Command against the exact VM.
- The process for granting the Terraform-created VM identity Storage Blob Data Reader on the private release container.
- Approved cost limit, review requirements and teardown process.

Use only Central India for resources created by this Terraform module. Do not reuse a CIDR from another capstone. Do not use 0.0.0.0/0 for SSH. Do not create role assignments yourself unless the trainer explicitly authorizes it.

## 2. Prepare the private control VM and clone the repo

Use the Azure portal at https://portal.azure.com and sign in with the assigned lab account using the approved authentication process. Do not put the portal password in a script, terminal command, Terraform file, GitHub secret or repository file.

Install base tools:

    sudo apt update
    sudo apt install -y git curl unzip zip jq python3 python3-venv openssh-client

Clone the repository and check out the infrastructure update branch:

    git clone https://github.com/mk27mk27/final-capstone-mk.git
    cd final-capstone-mk
    git fetch origin
    git checkout feature/central-india-managed-identity
    git pull --ff-only origin feature/central-india-managed-identity

Check the files and working tree:

    find . -maxdepth 4 -type f | sort
    git status --short

Keep the VM as the single working control environment. Do not copy private keys, tfvars, state, saved plans, Vault plaintext or credentials into Git.

## 3. Run the supplied V1 app locally before cloud work

Requirements: Node.js 20+ and Python 3. From the repository root:

    node --version
    python3 --version
    bash scripts/validate-local.sh

Expected: seven Node tests pass; JavaScript syntax checks pass; HTTP smoke test receives the homepage, health.json and version.json. This proves the starter works before cloud changes.

For manual browser acceptance, run:

    python3 -m http.server 8000 --bind 127.0.0.1 --directory RoomWise_GitHub_Application_V1/site

Open http://127.0.0.1:8000/ through a browser or an approved SSH port forward. Create a reservation, try the same room/date/time again (must reject), reserve the same time in a different room (must work), cancel the first record, filter cancelled records, reserve the freed slot, refresh, and verify browser storage remains. Open /health.json and /version.json. Stop the server with Ctrl+C.

Use synthetic meeting purposes only. Do not enter real employee or personal data. Capture test output and the working V1 app.

## 4. Create the SSH key for the RoomWise VM

Create a dedicated key on the private control VM:

    ssh-keygen -t ed25519 -f ~/.ssh/RoomWise -C roomwise-capstone -N ""
    chmod 600 ~/.ssh/RoomWise
    chmod 644 ~/.ssh/RoomWise.pub
    cat ~/.ssh/RoomWise.pub

Terraform reads the public key directly from ~/.ssh/RoomWise.pub using ssh_public_key_path; do not paste the key contents into Terraform code. The private key ~/.ssh/RoomWise stays on this control VM and must never be committed. The current observed public egress IP is 103.178.166.130, so the example SSH CIDR is 103.178.166.130/32. Recheck it with curl -4 https://api.ipify.org before planning and update it if the VM's egress address changes.

## 5. Prepare Azure login and Terraform inputs

Use the authentication procedure provided for the lab. If device-code login is approved:

    az login --use-device-code
    az account list --output table
    az account set --subscription "<TRAINER_APPROVED_SUBSCRIPTION_ID>"
    az account show --output table

Before running Terraform, verify the selected VM SKU and regional quota:

    az vm list-skus --location centralindia --resource-type virtualMachines --all --query "[?name=='Standard_B2ls_v2'].{Name:name,Restrictions:restrictions}" --output table
    az vm list-usage --location centralindia --output table

Enter the Terraform folder and create the local state directory:

    cd terraform
    mkdir -p state
    cp terraform.tfvars.example terraform.tfvars
    nano terraform.tfvars

The example already sets resource_group_name to RG-Birlasoft17 and location to centralindia. Keep location as centralindia; Terraform validation rejects another region.

Keep the reference values already present in terraform.tfvars: VNet 10.10.0.0/16, subnet 10.10.1.0/24, VM SKU Standard_B2ls_v2 (2 vCPU, 4 GiB RAM), Ubuntu 22.04 LTS Gen2, 64 GB StandardSSD_LRS, Linux username azureuser, and the resource names under the roomwise-birlasoft17 prefix. Replace the subscription ID. The example currently contains the observed SSH source CIDR 103.178.166.130/32 and public key path ~/.ssh/RoomWise.pub; recheck the public egress IP before planning and change the CIDR if it has changed. Terraform creates and attaches the user-assigned identity named roomwise-birlasoft17-uami; do not add a pre-existing identity resource ID. Before planning, confirm that the VNet range does not overlap any existing or peered lab network and that Standard_B2ls_v2 is available with sufficient quota in Central India. This 4-GiB VM must still run every case-study service: Nginx, Prometheus, Blackbox Exporter, Node Exporter and Grafana. Validate resource headroom during testing; do not silently remove or disable required services. Do not copy another team's public IP. Confirm the lab account is permitted to create a user-assigned identity and attach it to the VM. Never place the portal password, a client secret or a storage key in this file. terraform.tfvars is ignored by Git.

Terraform's backend is local at terraform/state/roomwise.tfstate on this private control VM. Back up this state securely using the approved process. The state and saved plan can contain sensitive infrastructure values. Do not commit them. A remote backend may only be used if the trainer has approved and supplied it.

## 6. Format, initialize, validate and plan Terraform

From the terraform directory:

    terraform fmt -recursive
    terraform init
    terraform validate
    terraform plan -out=tfplan
    terraform show tfplan

terraform init installs the AzureRM provider and generates .terraform.lock.hcl. Commit that lock file so provider selection is repeatable. Do not commit .terraform/, state, plans or terraform.tfvars.

Expected managed resources: Terraform-created user-assigned managed identity attached to the VM, VNet 10.10.0.0/16, subnet 10.10.1.0/24, NSG associated to the subnet, Standard static public IP, NIC and Linux VM Standard_B2ls_v2 (2 vCPU, 4 GiB RAM) with Ubuntu 22.04 LTS Gen2 and 64 GB StandardSSD_LRS disk. A data lookup references the existing RG-Birlasoft17 resource group. All resources created by this module must show location centralindia. Confirm no CIDR overlap and confirm VM SKU quota before apply.

Stop if the plan proposes creating/deleting a resource group, creating storage or OIDC resources, creating role assignments, or changing unrelated/shared resources. Review names, region, VM SKU, disk, NSG source CIDR, VNet CIDR and subnet range. Confirm the identity will be attached to this VM. Ask the trainer to review the plan before apply.

## 7. Apply and prove Terraform repeatability

Only after the trainer approves the plan and confirms the lab account has the required create/attach permissions:

    terraform apply tfplan

Capture the successful apply and Azure portal views of the RoomWise resources in RG-Birlasoft17. Then run:

    terraform plan -detailed-exitcode
    echo "Terraform plan exit code: $?"

Exit code 0 means there are no planned changes. Exit code 2 means a difference exists and must be understood; do not call it idempotent until explained and corrected.

Collect the outputs:

    terraform output
    terraform output -raw vm_public_ip
    terraform output -raw vm_resource_id
    terraform output -raw vm_admin_username
    terraform output -raw vm_managed_identity_resource_id
    terraform output -raw vm_managed_identity_client_id
    terraform output -raw vm_managed_identity_principal_id

Send the managed identity principal ID to the trainer and request Storage Blob Data Reader at the private release-container scope. The trainer must grant this data-plane role; identity creation alone does not grant Blob access. Send the VM resource ID to the trainer so the GitHub OIDC deployment identity can be authorized for Run Command against this exact VM. Do not create the role assignments yourself.

## 8. Prepare Ansible inventory and Vault secret

Install Ansible Core on the private control VM if it is not already installed:

    sudo apt update
    sudo apt install -y ansible-core

From the repository root:

    cd ansible
    cp inventory/hosts.ini.example inventory/hosts.ini
    nano inventory/hosts.ini

Set ansible_host to the Terraform VM public IP, ansible_user to azureuser and ansible_ssh_private_key_file to ~/.ssh/RoomWise. Confirm the source machine IP is allowed by the NSG.

Create the Grafana admin password file and encrypt it:

    cp group_vars/all/vault.yml.example group_vars/all/vault.yml
    openssl rand -hex 32

Paste the generated random value into group_vars/all/vault.yml, then:

    ansible-vault encrypt group_vars/all/vault.yml

The Vault file is ignored by Git; the encrypted file can be kept in the private workspace if organization policy permits. Never commit the Vault password. Use --ask-vault-pass for the playbook. Keep a safe, approved copy of the password.

## 9. Run Ansible and prove idempotency

Still in the ansible directory:

    ansible-inventory --graph
    ansible roomwise -m ping
    ansible-playbook site.yml --syntax-check
    ansible-playbook site.yml --ask-vault-pass
    ansible-playbook site.yml --ask-vault-pass

First run installs/configures Nginx, Azure CLI, Prometheus, Blackbox Exporter, Node Exporter and Grafana OSS. It creates a bootstrap website until the pipeline delivers V1. The second run should have no unexpected changes; once stable, the recap should show changed=0. A changed config may trigger a service restart during the first run.

The Grafana admin password is read from Ansible Vault. The playbook avoids logging the sensitive Grafana config task. Services bind to loopback. It does not open public monitoring ports.

Capture both Ansible recaps and prove the browser app/monitor services are not bound to a public interface.

## 10. Verify services on the Azure VM

Connect over SSH:

    ssh -i ~/.ssh/RoomWise azureuser@<VM_PUBLIC_IP>

On the VM, inspect:

    sudo systemctl status nginx prometheus prometheus-node-exporter prometheus-blackbox-exporter grafana-server --no-pager
    sudo ss -lntp
    curl -i http://127.0.0.1/health.json
    curl -i http://127.0.0.1:9090/-/ready
    curl -i http://127.0.0.1:9115/-/healthy
    curl -i http://127.0.0.1:3000/api/health

Expected listeners: Nginx 127.0.0.1:80; Prometheus 127.0.0.1:9090; Node Exporter 127.0.0.1:9100; Blackbox 127.0.0.1:9115; Grafana 127.0.0.1:3000. The bootstrap page will display until first release deploy.

## 11. Configure GitHub branch and environment controls

In GitHub repository Settings:

1. Under Rules / Branch protection (or Rulesets), protect master.
2. Require pull requests before merging; require the validate-and-package status check; block force pushes and deletion. Add a reviewer/required approval when a reviewer is available. Do not bypass checks just to merge.
3. Create a GitHub Actions environment named production. Add required reviewers if the trainer expects approval.
4. Add the repository or environment secrets listed below.
5. Add repository variable ENABLE_ROOMWISE_DEPLOYMENT as false initially, or leave it unset.

Required secrets:

- AZURE_CLIENT_ID: trainer-provided GitHub OIDC application/client ID.
- AZURE_TENANT_ID: trainer-provided tenant ID.
- AZURE_SUBSCRIPTION_ID: trainer-approved subscription ID.
- AZURE_VM_RESOURCE_ID: exact Terraform output vm_resource_id, after trainer authorization.
- AZURE_STORAGE_ACCOUNT: trainer-prepared private Blob storage account name.
- AZURE_BLOB_CONTAINER: trainer-prepared private container name.
- AZURE_VM_MI_CLIENT_ID: Terraform output vm_managed_identity_client_id for the identity attached to this VM.

Do not use the VM identity client ID as AZURE_CLIENT_ID. They are two different identities: AZURE_CLIENT_ID belongs to the trainer-configured GitHub OIDC application; AZURE_VM_MI_CLIENT_ID belongs to the managed identity attached to the VM.

The deployment job uses the production GitHub environment. This repository was created after 15 July 2026, so GitHub's immutable default OIDC subject format applies. For the current repository identity (owner mk27mk27, owner ID 196591413, repository final-capstone-mk, repository ID 1514753337) and the workflow environment production, the expected subject is:

    repo:mk27mk27@196591413/final-capstone-mk@1514753337:environment:production

The trainer must verify the actual token subject for the workflow and configure the federated identity credential to match it exactly. The issuer is https://token.actions.githubusercontent.com and the recommended audience is api://AzureADTokenExchange. If the repository is renamed/transferred or the workflow environment changes, the trust subject must be reviewed and updated.

The GitHub workload identity needs permission to upload blobs to the prepared private container and invoke Run Command on the exact VM. The VM user-assigned identity needs read permission on the private release blobs. The trainer supplies/configures these permissions. Do not create federated credentials, secrets containing client secrets, role assignments or storage keys.

## 12. Understand and test the CI workflow

The workflow .github/workflows/ci-cd.yml targets the repository's actual default branch, master.

On every PR to master and push to master, the validate-and-package job runs:

- seven Node.js V1 tests;
- JavaScript syntax checks;
- a local HTTP smoke test of index, health and version files;
- version stamping from APP_VERSION and the full commit SHA;
- a ZIP of only the site directory and a SHA-256 checksum;
- upload of both files as a GitHub Actions artifact.

The PR job receives only contents: read. It has no Azure login and no OIDC token permission. The deployment job is skipped unless the event is a master push/manual run and the trainer-controlled ENABLE_ROOMWISE_DEPLOYMENT variable equals true.

Open a PR from feature/central-india-managed-identity to master. Confirm validate-and-package passes and that no deployment runs. Merge only after review and trainer approval. On master, the CI workflow should package V1. Keep deployment disabled until the trainer confirms OIDC, permissions, Blob access, VM resource ID and managed identity access.

## 13. Enable and perform the V1 deployment

Only after the trainer confirms all deployment prerequisites, set ENABLE_ROOMWISE_DEPLOYMENT=true. A reviewed push to master then does:

1. Download the immutable ZIP/checksum artifact.
2. Authenticate with Azure using GitHub OIDC.
3. Upload the ZIP and checksum into the private Blob container.
4. Invoke RunShellScript on the exact VM resource ID.
5. On the VM, sign in with its attached managed identity and download the private files.
6. Validate the Blob checksum and expected version/commit inside health/version metadata.
7. Extract into a new version-specific release directory.
8. Atomically switch /var/www/roomwise/current.
9. Check HTTP 200, health JSON, version and full commit SHA.
10. Restore the previous current symlink if post-switch validation fails.
11. Write a UTC CSV deployment record and upload Run Command output as workflow evidence.

Check Actions summary and download the release/evidence artifacts. A green GitHub job is not sufficient on its own; verify the exact version and commit running on the VM.

## 14. Open the website and Grafana through SSH tunnel

From the machine with the browser, open a terminal and run (replace key path, user and public IP):

    ssh -N -i ~/.ssh/RoomWise \
      -L 127.0.0.1:8080:127.0.0.1:80 \
      -L 127.0.0.1:3000:127.0.0.1:3000 \
      azureuser@<VM_PUBLIC_IP>

Keep that terminal open. Browse:

- RoomWise: http://127.0.0.1:8080/
- Grafana: http://127.0.0.1:3000/

Sign in with the Grafana admin password held in Ansible Vault. Confirm the Prometheus data source is healthy and the RoomWise - SRE Overview dashboard loads. Keep the same browser and origin during V1-to-V2 validation so localStorage remains available.

## 15. Validate monitoring, SLI, SLO and alert rules

Prometheus scrapes every 15 seconds. In Grafana inspect:

- probe_success: 1 means the probe observed an HTTP response meeting the configured 200 expectation; 0 means probe failure.
- probe_http_status_code: observed HTTP status.
- probe_duration_seconds: observed HTTP response duration; the dashboard shows a rolling p95 estimate when enough samples exist.
- Node Exporter CPU, memory and root filesystem metrics.
- sample count panel: number of probe samples observed in the rolling 5-minute period. Missing samples are not counted as successful probes.
- 5-minute and 24-hour observed availability.

The demonstration SLO is 99% successful observed HTTP probes. The error budget is 1%. The dashboard shows estimated remaining error budget over the last 24 hours. Always report the sample count and time window alongside the ratio. This is a teaching SLI from a single VM-local probe, not a measurement of global user availability.

Alert rules:

- app probe failure for 1 minute;
- response duration above 500 ms for 5 minutes;
- probe data absent for the missing-data window;
- Node Exporter unavailable for 2 minutes.

Inspect Prometheus Alerts or Grafana alerting for pending/firing/resolved state. No-data is a distinct condition, not 100% availability. Review /var/log/nginx/access.log and /var/log/nginx/error.log for HTTP troubleshooting. Do not claim booking transaction failures: RoomWise has no backend or server-side transaction log.

For deployment comparisons, create a Grafana dashboard annotation for V1 and V2: build ID, commit SHA, UTC timestamp and release status.

## 16. Run a controlled outage and recovery

Get trainer approval and confirm nobody else relies on the VM. Keep the SSH session open. On the VM:

    date -u
    sudo systemctl stop nginx

Wait long enough for the probe alert to move from pending to firing. Capture the alert, probe failure and timestamp. Investigate:

    sudo systemctl status nginx --no-pager
    sudo journalctl -u nginx --since "10 minutes ago" --no-pager
    sudo tail -n 50 /var/log/nginx/error.log

Restore:

    sudo systemctl start nginx
    sudo systemctl status nginx --no-pager
    curl -i http://127.0.0.1/health.json

Wait for the probe to recover and the alert to resolve. Record outage start, alert firing, mitigation/restart, recovery and resolved times. Calculate detection and recovery duration from your captured timestamps. This tests the web process only; the VM-local monitor cannot independently observe a total VM outage. Do not stop the VM or disrupt a shared resource without explicit permission.

## 17. Demonstrate deployment rollback

Only do this after a healthy V1 is already running and the trainer approves a controlled release test. In GitHub Actions, manually dispatch RoomWise CI and CD on master and set rollback_rehearsal=true.

The run packages a new run-ID artifact, uploads it to Blob and invokes the VM script with a forced post-switch verification failure. The script should restore the previous current release and log ROLLED_BACK. The workflow should fail because it did not receive the expected SUCCESS marker. This failing workflow is expected for this exercise. Confirm the site still serves the previous version, check /var/log/roomwise/deployments.csv on the VM, and retain the failed run/evidence artifact.

Never run the rehearsal before the first good release exists. Never use a production or shared environment without trainer approval.

## 18. Implement the V2 request on a feature branch

After V1 deployment, tests, monitoring, outage and rollback evidence are complete:

    git checkout master
    git pull --ff-only origin master
    git checkout -b feature/v2-attendee-capacity

Implement the attendee field in the booking form. Capacities: Cedar 6, Maple 12, Oak 20. Only integers in the range 1..capacity are valid. Reject missing, zero, negative, fractional and too-large values. Store attendees in each new record and show the count in the reservations list. For legacy V1 records with no attendees property, display "Not recorded". Keep the same localStorage key roomwise-reservations-v1.

The precise implementation sequence and validation expression are in docs/v2-change-guide.md. Do not edit the V1 production browser storage schema by deleting old entries.

Change APP_VERSION from 1.0.0 to 2.0.0 on this feature branch. Keep the seven V1 tests and add tests for valid capacity, over-capacity, all invalid counts and V1 compatibility.

## 19. Demonstrate a failing V2 test, fix it and merge

First run:

    bash scripts/validate-local.sh

Add the V2 capacity tests. Temporarily introduce one deliberate error in the attendee validation (for example, invert the upper-bound comparison) and push that test commit. The PR workflow must fail on the new test. Capture the failed Actions result.

Correct the validation; rerun all tests locally; push the fix. Open/update the PR to master. Review the code, ensure all tests pass, obtain the required review and merge. Never merge the intentionally failing commit. After merge, the push to master packages version 2.0.0 and triggers deployment only if trainer deployment remains enabled.

## 20. Prove V2 behaviour and backward compatibility

Use the same browser and tunnel URL used for V1:

- existing V1 reservations still appear;
- legacy attendee values display "Not recorded";
- Cedar accepts 1..6 and rejects 7;
- Maple accepts 1..12 and rejects 13;
- Oak accepts 1..20 and rejects 21;
- zero, negative, fractional and missing values are rejected;
- new successful reservations show the attendee count;
- release label displays 2.0.0 and the new full commit SHA is visible in version.json.

Capture the V2 PR, failing test, passing test, successful deployment and browser evidence. Add V2 deployment annotation and compare V1/V2 monitoring windows.

## 21. Evidence checklist mapped to the rubric

- Local application (10): V1 homepage, seven tests, create/duplicate reject/cancel/filter/refresh persistence, health/version JSON.
- Azure IaC (20): approved architecture diagram, reviewed Terraform plan, successful apply, Azure portal resources, second plan with exit code 0, lock file and state hygiene.
- Host configuration (10): Ansible play, services healthy, ports bound to loopback, second run changed=0.
- V1 GitHub Actions (20): passing PR CI, artifact ZIP and SHA-256, OIDC-only master deployment, Blob upload, Run Command success, HTTP/version checks, rollback gate.
- V2 change (15): feature PR, capacity tests and deliberate failed/fixed run, legacy data compatibility, version 2.0.0 deployment.
- SRE monitoring (15): Grafana dashboards, sample-counted availability, p95 estimate, host metrics, alert firing/resolution, logs, SLO/error budget, release annotations.
- Resilience/security (7): controlled outage and recovery, rollback proof, private endpoints, restricted SSH, least-privilege identities, cost and cleanup evidence.
- Documentation/defence (3): README, architecture, runbook, screenshots and clear explanation of your own work.

## 22. Cleanup only after trainer approval

Export evidence first. Confirm the exact Terraform workspace and state file. Inspect the destroy plan. Obtain trainer approval:

    cd terraform
    terraform plan -destroy -out=destroy.tfplan
    terraform show destroy.tfplan

The destroy plan should delete only RoomWise resources created by this module, including the user-assigned managed identity, VM, network and disk resources. It must not delete RG-Birlasoft17, Blob storage, GitHub OIDC configuration or trainer-managed role assignments. Apply only after trainer approval:

    terraform apply destroy.tfplan

Keep state and evidence according to the trainer's retention instructions.

## Final presentation points

Explain that Terraform is the IaC implementation tool; it creates the Central India network, VM and user-assigned managed identity. Ansible applies idempotent guest configuration; GitHub Actions validates and releases immutable ZIP artifacts; OIDC avoids long-lived Azure credentials in the pipeline; VM Managed Identity reads the private Blob after the trainer grants Blob Data Reader; SHA-256 protects artifact integrity; versioned directories and atomic symlink switching enable rollback; Prometheus and Grafana provide host and HTTP signals. Be explicit that this is a browser-local demo booking app, not a shared production booking service.