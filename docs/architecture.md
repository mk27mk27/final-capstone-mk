# RoomWise target architecture

## Runtime path

Employee browser -> SSH local tunnel -> Nginx on 127.0.0.1:80 -> versioned static release directory -> HTML, CSS and JavaScript in the browser.

The browser stores demonstration reservations in localStorage. This is origin-specific browser storage, not a central reservation database.

## Provisioning path

Private control VM -> Terraform using approved Azure lab access -> existing RG-Birlasoft17 resource group -> Central India VNet (10.10.0.0/16), subnet (10.10.1.0/24), NSG, Standard static public IP, NIC, Terraform-created user-assigned managed identity and Ubuntu 22.04 LTS Gen2 VM.

The VM request is Standard_B2ls_v2 (2 vCPU, 4 GiB RAM) with a 64 GB StandardSSD_LRS OS disk. Because the case-study monitoring stack shares this VM, validate CPU and memory headroom under the expected Prometheus and Grafana workload. Confirm VNet/subnet non-overlap and regional VM SKU quota before apply. The actual public SSH source CIDR and public-key path are supplied by the operator, never copied from another team.

Terraform creates the user-assigned managed identity in RG-Birlasoft17 and attaches it to the VM. After apply, the trainer grants that identity Storage Blob Data Reader at the private release-container scope. The resource group, Blob storage and role assignment are not created by this Terraform module.

Ansible connects over restricted SSH and configures Nginx, Azure CLI, Prometheus, Blackbox Exporter, Node Exporter and Grafana OSS. It can be rerun without changing already-correct configuration.

## Release path

Pull request -> GitHub-hosted validation/package job -> Node tests, JavaScript syntax checks and HTTP smoke tests -> ZIP containing only the site web-root files and SHA-256 checksum -> GitHub artifact.

Reviewed push to master, after deployment has been enabled -> trainer-configured GitHub OIDC login -> upload ZIP and checksum to the trainer-prepared private Blob container -> Azure Run Command against the exact trainer-authorized VM resource ID -> VM managed identity downloads files -> checksum and version/commit validation -> version-specific release directory -> atomic current symlink switch -> HTTP/health/version checks -> rollback to previous symlink if any post-switch check fails.

The GitHub OIDC application and federated credential remain trainer-provided. The immutable subject for the current production environment is documented in docs/implementation-runbook.md. No client secret is stored in GitHub Actions.

## Monitoring path

Blackbox Exporter probes the actual Nginx web root over loopback. Node Exporter provides Linux host metrics. Prometheus scrapes both and evaluates recording/alert rules. Grafana OSS reads Prometheus and serves the provisioned RoomWise SRE dashboard over 127.0.0.1:3000.

## Security boundaries

- Azure resources created by Terraform are restricted to Central India and the existing RG-Birlasoft17 resource group.
- NSG inbound: SSH TCP/22 only from your approved source CIDR.
- Nginx, Prometheus, Grafana, Node Exporter and Blackbox Exporter bind to loopback.
- Access application and Grafana using an SSH tunnel; do not open ports 80, 3000, 9090, 9100 or 9115 publicly.
- GitHub PR jobs have no Azure login permission. Only the master deployment job requests an OIDC token.
- The trainer creates/configures the GitHub OIDC federation and role assignments. Terraform creates the VM user-assigned managed identity but does not grant it Blob access.
- Release Blob container remains private. State and secrets remain outside Git.

## Operational limitations to disclose

- The app has no server-side booking transactions. Do not invent booking transaction error rates or distributed traces.
- The HTTP probe is co-located on the VM. If the VM itself fails, Prometheus and the probe fail together; an Azure platform metric or approved external probe is needed to see that outage independently.
- The 99% SLO is a demonstration objective over observed probe samples, not a claim of global internet availability.
- Docker is optional in the brief and is not required for this static Nginx deployment.