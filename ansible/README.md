# Ansible host configuration

Run from the repository root after Terraform provisions the VM and SSH is permitted from your approved source IP.

1. Install Ansible Core on the private control VM.
2. Copy inventory/hosts.ini.example to inventory/hosts.ini and set the Terraform public IP, Linux username and private key path.
3. Copy group_vars/all/vault.yml.example to group_vars/all/vault.yml. Replace the password with a long random secret.
4. Run ansible-vault encrypt group_vars/all/vault.yml. Do not store the vault password in Git.
5. Verify SSH using the inventory host, then run:

       ansible-inventory --graph
       ansible roomwise -m ping
       ansible-playbook site.yml --syntax-check
       ansible-playbook site.yml --ask-vault-pass
       ansible-playbook site.yml --ask-vault-pass

The second playbook run should show changed=0 for tasks once the system is stable. A service restart after a changed config is expected on the first run. Capture the play recap from both runs.

The playbook installs Nginx, Azure CLI, Prometheus, Blackbox Exporter, Node Exporter and Grafana OSS. Nginx and all monitoring endpoints bind to loopback. Do not add public NSG rules for those ports.
