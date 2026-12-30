# RoomWise - Cloud and DevOps Capstone

This repository contains the RoomWise V1 static meeting-room reservation application and the supporting Azure infrastructure, Ansible host configuration, GitHub Actions release pipeline, deployment/rollback script and SRE monitoring configuration.

## Current application facts

- Static HTML, CSS and JavaScript; no database, API server, authentication service, npm package installation or Docker runtime is required.
- Browser reservations use the existing localStorage key roomwise-reservations-v1. Data belongs to the browser and URL origin; different users and the local and cloud copies do not share booking records.
- V1 contains seven Node.js unit tests.
- The deployable web root is RoomWise_GitHub_Application_V1/site. Tests stay outside the web root.
- V2 is a later controlled change: attendee-capacity validation while retaining V1 browser records and the same localStorage key.

## Lab deployment settings

- Azure portal: https://portal.azure.com
- Existing resource group: RG-Birlasoft17
- Azure region for all RoomWise resources: Central India (centralindia)
- Terraform reference network: VNet 10.10.0.0/16, subnet 10.10.1.0/24.
- VM request: Standard_B2ls_v2 (2 vCPU, 4 GiB RAM), Ubuntu 22.04 LTS Gen2, 64 GB StandardSSD_LRS.
- Confirm the CIDR ranges do not overlap existing lab networks and verify SKU availability/quota before applying. The example SSH source CIDR is currently 103.178.166.130/32, and the public key path is ~/.ssh/RoomWise.pub. Recheck the control VM's public egress IP before planning and update the CIDR if it changes.

## Repository map

- RoomWise_GitHub_Application_V1/ - supplied V1 application and tests.
- terraform/ - Central India network, NSG, public IP, NIC, user-assigned managed identity and Linux VM definitions.
- ansible/ - idempotent Nginx, Azure CLI, Prometheus, Blackbox Exporter, Node Exporter and Grafana OSS configuration.
- monitoring/grafana/ - provisioned RoomWise SRE dashboard.
- scripts/ - local validation and VM-side release deployment/rollback.
- .github/workflows/ci-cd.yml - pull-request CI and master-only OIDC deployment.
- docs/ - architecture, runbook and V2 change guidance.

## Required order

1. Read the official capstone requirements PDF and evaluation rubric in the repository.
2. Run and verify the supplied V1 application locally.
3. Verify 10.10.0.0/16 and 10.10.1.0/24 do not overlap existing lab networks. Check that Standard_B2ls_v2 is available and within quota in Central India. This VM has 4 GiB RAM, so validate the full case-study monitoring stack for resource pressure without removing required services. Confirm the lab account can create and attach a user-assigned managed identity.
4. Configure terraform/terraform.tfvars with the approved subscription ID, your SSH source CIDR and your SSH public-key path. Other reference values are prefilled.
5. Review the Terraform plan, get required trainer approval, apply, and confirm a second plan has no unexpected changes.
6. Give the created managed identity principal ID to the trainer and obtain Storage Blob Data Reader on the private release container. Obtain the trainer-created OIDC app details and confirm its permissions.
7. Run Ansible manually from the private Linux control VM against the RoomWise Azure VM. Capture connectivity, provisioning, idempotency and service-verification evidence; see `ansible/README.md`.
8. Configure the GitHub production environment and Azure OIDC secrets. Leave ENABLE_ROOMWISE_DEPLOYMENT unset/false until trainer authorization is confirmed.
9. Verify CI on a pull request. After manual Ansible provisioning, run the CD workflow to deploy V1; validate health/version endpoints, the SRE dashboard, alerts, the controlled outage and rollback rehearsal.
10. Implement V2 on a feature branch only after V1 evidence is captured; use docs/v2-change-guide.md.

The detailed step-by-step guide is docs/implementation-runbook.md.

## Important security boundaries

- Terraform uses the existing RG-Birlasoft17 resource group and creates RoomWise resources only in Central India. It does not create or delete the resource group.
- Terraform creates the VM's user-assigned managed identity and attaches it to the VM. The trainer grants that identity Blob data read access; Terraform does not create role assignments.
- The trainer owns the GitHub OIDC app registration/federated credential and the GitHub deployment identity's Blob upload and VM Run Command permissions.
- The network security group permits SSH only from your approved CIDR. Nginx, Grafana, Prometheus and exporters listen on loopback; use SSH tunnels.
- The Azure Blob container must remain private. The GitHub OIDC identity uploads ZIP/checksum files; the VM managed identity downloads them.
- Do not commit terraform.tfvars, Terraform state/plans, private SSH keys, Ansible Vault plaintext, lab passwords, client secrets or storage keys.
- Docker is optional in the assignment and is intentionally not added to the baseline. Nginx serves the static site directly.

## Branch convention

The repository uses `main` as its deployment branch and `development` for ongoing work. Pull requests into `main` run CI validation and packaging. Pushes to `main` and manual dispatch can run Azure deployment and post-deployment verification when `ENABLE_ROOMWISE_DEPLOYMENT` is set to `true`.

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

See the official brief and rubric for the assessment criteria and evidence requirements.