# RoomWise Ansible host configuration

Ansible configures the RoomWise Azure target VM. Stage 3 runs Ansible from a GitHub-hosted Ubuntu runner over SSH. A manual run from the private Linux control VM is also documented below for maintenance and recovery.

## CI/CD workflow boundary

The GitHub Actions workflow contains five ordered stages:

1. **CI Stage 1 – Build and Test:** unit tests, JavaScript syntax checks and HTTP smoke tests.
2. **CI Stage 2 – Build and Package:** creates an immutable ZIP release and SHA-256 checksum.
3. **CD Stage 3 – Ansible Provisioning:** configures Nginx, Prometheus, Alertmanager, Mailpit, exporters and Grafana.
4. **CD Stage 4 – Azure Application Deployment:** uploads the validated package to private Azure Blob Storage and invokes the Azure VM deployment script through Azure Run Command.
5. **CD Stage 5 – Post-Deployment Verification:** checks application health/version and monitoring services.

Stage 3 runs for pushes to main or manual dispatch when repository variable ENABLE_ROOMWISE_DEPLOYMENT is true. Pull requests run Stages 1 and 2 only. Stage 4 waits for Stage 3; Stage 5 waits for Stage 4.

Pull requests run CI Stages 1 and 2 only. Pushes to `main` and manual workflow dispatch run CD Stages 3–5 when repository variable `ENABLE_ROOMWISE_DEPLOYMENT` is `true`. Stage 3 depends on successful Stage 2 packaging; Stage 4 depends on successful Stage 3 provisioning; Stage 5 depends on successful Stage 4 deployment.

## Manual Ansible execution from the private control VM

Run these commands on the private Linux VM that you use as your control machine, from the cloned repository root. The target is the RoomWise Azure VM, not the control VM itself.

### 1. Install Ansible Core

```bash
cd ansible
python3 -m venv .venv
. .venv/bin/activate
python -m pip install --upgrade pip
python -m pip install ansible-core
ansible --version
```

### 2. Configure the target inventory

```bash
cp inventory/hosts.ini.example inventory/hosts.ini
```

Edit `inventory/hosts.ini` and confirm these values:

- `ansible_host`: RoomWise Azure VM public IP.
- `ansible_user`: `azureuser`.
- `ansible_ssh_private_key_file`: `~/.ssh/RoomWise`.
- `ansible_python_interpreter`: `/usr/bin/python3`.

Example:

```ini
[roomwise]
roomwise-vm ansible_host=20.235.107.97 ansible_user=azureuser ansible_ssh_private_key_file=~/.ssh/RoomWise ansible_python_interpreter=/usr/bin/python3
```

Confirm SSH access before running Ansible:

```bash
ssh -i ~/.ssh/RoomWise -o IdentitiesOnly=yes azureuser@20.235.107.97
```

Exit the SSH session, then test Ansible connectivity:

```bash
ansible roomwise -i inventory/hosts.ini -m ping
```

Expected result includes `"ping": "pong"`.

### 3. Create and encrypt the Grafana credential

For this temporary lab configuration, both the Ansible Vault password and Grafana administrator password are `admin`. Do not reuse these credentials outside the isolated lab.

Create the Vault password file with restricted permissions:

```bash
umask 077
printf '%s' 'admin' > /tmp/roomwise-vault-password
```

Create the Ansible variable file and encrypt it immediately:

```bash
mkdir -p group_vars/all
cat > group_vars/all/vault.yml <<'EOF'
vault_grafana_admin_password: "admin"
EOF

ansible-vault encrypt group_vars/all/vault.yml --vault-password-file /tmp/roomwise-vault-password
```

The plaintext value is encrypted in `group_vars/all/vault.yml`. Do not commit an unencrypted Vault file or the temporary password file.

### 4. Validate and run the playbook

```bash
ansible-playbook -i inventory/hosts.ini site.yml --syntax-check
ansible-playbook -i inventory/hosts.ini site.yml --vault-password-file /tmp/roomwise-vault-password
```

Run it a second time to demonstrate idempotency:

```bash
ansible-playbook -i inventory/hosts.ini site.yml --vault-password-file /tmp/roomwise-vault-password
```

Review the second play recap. It should report no unexpected changes.

### 5. Verify services on the Azure target

From the control VM, use Ansible to verify the managed services:

```bash
ansible roomwise -i inventory/hosts.ini -b -m command -a 'systemctl is-active nginx prometheus prometheus-alertmanager mailpit prometheus-node-exporter prometheus-blackbox-exporter grafana-server'
```

Check local service endpoints on the target VM:

```bash
ansible roomwise -i inventory/hosts.ini -b -m shell -a 'curl -fsS http://127.0.0.1/health.json && curl -fsS http://127.0.0.1:9090/-/ready && curl -fsS http://127.0.0.1:9115/-/healthy && curl -fsS http://127.0.0.1:3000/api/health'
```

Grafana uses the administrator username `admin` and the lab password `admin`. The playbook configures Grafana from the encrypted Vault variable.

When finished, remove the temporary Vault password file:

```bash
rm -f /tmp/roomwise-vault-password
```

Keep `group_vars/all/vault.yml` encrypted if retained for repeat runs. Keep `inventory/hosts.ini` and all secrets out of Git.

## Evidence to capture

Capture these screenshots for the capstone report:

1. **Ansible environment:** `ansible --version` from the private control VM.
2. **Inventory and connectivity:** sanitized `inventory/hosts.ini` (do not show private key contents) and successful `ansible roomwise -i inventory/hosts.ini -m ping`.
3. **Provisioning execution:** Ansible play output showing successful tasks and the final `PLAY RECAP`.
4. **Idempotency:** second playbook run and its recap showing no unexpected changes.
5. **Service validation:** output showing Nginx, Prometheus, Node Exporter, Blackbox Exporter and Grafana active, plus successful health endpoints.
6. **Grafana:** RoomWise SRE dashboard with Prometheus data source connected.

Do not include passwords, private keys, unencrypted Vault content, access tokens or other credentials in screenshots.

## Managed services

The playbook installs and configures:

- Nginx
- Azure CLI
- Prometheus
- Prometheus Node Exporter
- Prometheus Blackbox Exporter
- Grafana OSS

Nginx and monitoring endpoints bind to loopback. Do not add public NSG rules for ports 80, 3000, 9090, 9100 or 9115. Access monitoring interfaces through the approved SSH tunnel path.


## Alert email flow: Prometheus, Alertmanager and Mailpit

Prometheus evaluates alert rules and sends firing/resolved alerts to Alertmanager. Alertmanager sends SMTP messages to Mailpit on loopback. Mailpit stores those messages for inspection; it is a test inbox and does **not** forward alerts to Gmail, Outlook or any real mailbox.

| Service | Loopback endpoint | Purpose |
|---|---|---|
| Prometheus | `127.0.0.1:9090` | Metrics and rule evaluation |
| Alertmanager | `127.0.0.1:9093` | Alert grouping and SMTP notification |
| Mailpit SMTP | `127.0.0.1:1025` | Alertmanager SMTP destination |
| Mailpit UI | `127.0.0.1:8025` | View captured alert emails |
| Mailpit metrics | `127.0.0.1:8026/metrics` | Mailpit telemetry |
| Grafana | `127.0.0.1:3000` | SRE dashboard |

The recipient defaults to `sre-team@roomwise.local`. This is a test inbox address label, not a real mailbox. SMTP is unauthenticated because the listener is restricted to loopback on this isolated VM.

### Open the Mailpit inbox securely

From a machine with SSH access to the Azure VM:

```bash
ssh -i ~/.ssh/RoomWise -L 8025:127.0.0.1:8025 -L 3000:127.0.0.1:3000 azureuser@YOUR_VM_PUBLIC_IP
```

Open `http://127.0.0.1:8025` for Mailpit and `http://127.0.0.1:3000` for Grafana. Do not expose ports 1025, 8025, 8026 or 9093 through the Azure NSG.

### Test the alert path

After provisioning, briefly stop Nginx during a controlled test window. Wait for the configured alert duration, inspect Mailpit for the firing notification, start Nginx again, and confirm the resolved notification. Do not do this during a live demonstration or when availability is required.

### GitHub production environment secrets for Stage 3

Configure these secrets in the repository's `production` environment:

- `AZURE_VM_PUBLIC_IP`
- `AZURE_VM_SSH_USER`
- `ANSIBLE_SSH_PRIVATE_KEY`
- `ANSIBLE_KNOWN_HOSTS` (verified host key entry)
- `ANSIBLE_VAULT_PASSWORD`
- `GRAFANA_ADMIN_PASSWORD`

The workflow creates inventory and the encrypted Vault file only in the runner workspace and removes temporary credentials after the playbook. Never commit private keys, generated inventory or an unencrypted Vault file.
