# RoomWise - Cloud and DevOps Capstone

This repository contains the RoomWise V1 static meeting-room reservation application and the supporting Azure infrastructure, Ansible host configuration, GitHub Actions release pipeline, deployment/rollback script and SRE monitoring configuration.

## Current application facts

- Static HTML, CSS and JavaScript; no database, API server, authentication service, npm package installation or Docker runtime is required.
- Browser reservations use the existing localStorage key roomwise-reservations-v1. Data belongs to the browser and URL origin; different users and the local and cloud copies do not share booking records.
- V1 contains seven Node.js unit tests.
- The deployable web root is RoomWise_GitHub_Application_V1/site. Tests stay outside the web root.
- V2 is a later controlled change: attendee-capacity validation while retaining V1 browser records and the same localStorage key.

## Repository map

- RoomWise_GitHub_Application_V1/ - supplied V1 application and tests.
- terraform/ - Azure network, NSG, public IP, NIC and Linux VM definitions. The trainer-supplied resource group and user-assigned managed identity are inputs, not resources created here.
- ansible/ - idempotent Nginx, Azure CLI, Prometheus, Blackbox Exporter, Node Exporter and Grafana OSS configuration.
- monitoring/grafana/ - provisioned RoomWise SRE dashboard.
- scripts/ - local validation and VM-side release deployment/rollback.
- .github/workflows/ci-cd.yml - pull-request CI and master-only OIDC deployment.
- docs/ - architecture and V2 change guidance.

## Required order

1. Read the official capstone requirements PDF and evaluation rubric in the repository.
2. Run and verify the supplied V1 application locally.
3. Confirm the assigned Azure resource group, region, VM size, unused VNet/subnet CIDRs, SSH source CIDR, private Blob container, user-assigned VM identity and GitHub OIDC permissions with the trainer.
4. Configure terraform/terraform.tfvars on the private control VM and generate the Terraform provider lock file with terraform init.
5. Review the Terraform plan, get the required review, apply, and confirm a second plan has no unexpected changes.
6. Configure Ansible inventory and an encrypted Ansible Vault password; run the playbook twice and check the second run for idempotency.
7. Configure the GitHub production environment and secrets. Leave ENABLE_ROOMWISE_DEPLOYMENT unset/false until trainer authorization is confirmed.
8. Verify CI on a pull request. After V1 is deployed, validate health/version endpoints, the SRE dashboard, alerts, the controlled outage and rollback rehearsal.
9. Implement V2 on a feature branch only after V1 evidence is captured; use docs/v2-change-guide.md.

The detailed step-by-step guide is the companion RoomWise implementation runbook PDF supplied with this repository update.

## Important security boundaries

- Terraform uses an existing trainer-assigned resource group. Do not create, modify or delete shared/control-plane resources.
- The VM is assigned only the supplied user-assigned managed identity. Role assignments and GitHub OIDC federation are trainer-owned.
- The network security group permits SSH only from the trainer-approved CIDR. Nginx, Grafana, Prometheus and exporters listen on loopback; use SSH tunnels.
- The Azure Blob container must remain private. The GitHub OIDC release identity uploads ZIP/checksum files; the VM managed identity downloads them.
- Do not commit terraform.tfvars, Terraform state/plans, private SSH keys, Ansible Vault plaintext or credentials.
- Docker is optional in the assignment and is intentionally not added to the baseline. Nginx serves the static site directly.

## Branch convention

The repository currently uses master as its default branch. The included workflow and branch-protection instructions target master. Keep that name consistently, or rename the GitHub default branch and update workflow branch filters and trainer OIDC subject before deployment.

## Useful commands

From the repository root:

    bash scripts/validate-local.sh

Terraform:

    cd terraform
    terraform fmt -recursive
    terraform init
    terraform validate
    terraform plan -out=tfplan

Ansible:

    cd ansible
    ansible-playbook -i inventory/hosts.ini site.yml --ask-vault-pass

See the official brief and rubric for the complete evidence and marking requirements.
