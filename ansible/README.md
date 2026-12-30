# RoomWise Ansible host configuration

Ansible is the configuration-management stage of the RoomWise five-stage GitHub Actions pipeline.

## Automated CI/CD execution

Stage 3 (Ansible Provisioning) runs on a GitHub-hosted `ubuntu-latest` runner. No self-hosted GitHub Actions runner or custom runner label is required.

The GitHub-hosted runner connects to the RoomWise Azure VM over SSH. The VM's Network Security Group must permit TCP/22 from the GitHub-hosted runner's source IP ranges. GitHub-hosted runner IP ranges can change; use the published GitHub Actions IP ranges and restrict access as tightly as your environment permits. Do not expose SSH to `0.0.0.0/0`. If your security policy does not permit GitHub-hosted runner IP ranges, use an Azure-native deployment method instead of opening SSH broadly.

Configure the following secrets in GitHub > Settings > Environments > production:

| Secret | Purpose |
|---|---|
| `AZURE_VM_PUBLIC_IP` | Public IP of the RoomWise Azure VM |
| `AZURE_VM_SSH_USER` | VM SSH username |
| `ANSIBLE_SSH_PRIVATE_KEY` | Private key matching the VM's authorized SSH public key |
| `ANSIBLE_KNOWN_HOSTS` | Verified SSH host-key line for the VM |
| `ANSIBLE_VAULT_PASSWORD` | Password used to encrypt the generated Ansible Vault file |
| `GRAFANA_ADMIN_PASSWORD` | Grafana administrator password; use at least 24 characters |

The workflow installs Ansible Core in a temporary Python virtual environment, generates a temporary inventory and encrypted `ansible/group_vars/all/vault.yml` at runtime, and removes temporary key, inventory, vault password and generated vault file when the provisioning step exits. Do not commit private keys, plaintext vault files or passwords.

Set repository variable `ENABLE_ROOMWISE_DEPLOYMENT` to `true` only when the production environment secrets and VM SSH access are ready. The production pipeline then executes these five stages in order:

1. CI validation and application tests.
2. Build, package and checksum.
3. Ansible server provisioning.
4. Azure Blob upload and VM application deployment.
5. Post-deployment application and monitoring verification.

Pull requests run validation and packaging only. They do not provision or deploy production resources.

## Manual Ansible execution

For manual maintenance from the private control VM:

1. Install Ansible Core.
2. Copy `inventory/hosts.ini.example` to `inventory/hosts.ini` and set the VM public IP, SSH username and private key path.
3. Copy `group_vars/all/vault.yml.example` to `group_vars/all/vault.yml`, replace the placeholder with a strong Grafana password, and encrypt it:

       ansible-vault encrypt group_vars/all/vault.yml

4. Verify connectivity and syntax:

       ansible-inventory --graph
       ansible roomwise -m ping
       ansible-playbook site.yml --syntax-check

5. Run the playbook:

       ansible-playbook site.yml --ask-vault-pass

The second stable playbook run should show no unexpected changes. Capture the Ansible play recap as project evidence.

## Managed services

The playbook installs and configures:

- Nginx
- Azure CLI
- Prometheus
- Prometheus Node Exporter
- Prometheus Blackbox Exporter
- Grafana OSS

Nginx and monitoring endpoints bind to loopback. Do not add public NSG rules for ports 80, 3000, 9090, 9100 or 9115. Application access is through the approved SSH tunnel path described in the implementation runbook.
