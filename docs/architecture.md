# RoomWise target architecture

## Runtime path
Employee browser -> SSH local tunnel -> Nginx on 127.0.0.1:80 -> versioned static release directory -> HTML, CSS and JavaScript in the browser.

The browser stores demonstration reservations in localStorage. This is origin-specific browser storage, not a central reservation database.

## Provisioning path
Private control VM -> Terraform using approved Azure operator access -> existing assigned resource group -> VNet, subnet, NSG, Standard static public IP, NIC and Ubuntu VM -> attach only the trainer-supplied user-assigned managed identity.

Ansible connects over restricted SSH and configures Nginx, Azure CLI, Prometheus, Blackbox Exporter, Node Exporter and Grafana OSS. It can be rerun without changing already-correct configuration.

## Release path
Pull request -> GitHub-hosted validation/package job -> Node tests, JavaScript syntax checks and HTTP smoke tests -> ZIP containing only the site web-root files and SHA-256 checksum -> GitHub artifact.

Reviewed push to master, after deployment has been enabled -> GitHub OIDC login -> upload ZIP and checksum to the trainer-prepared private Blob container -> Azure Run Command against the exact trainer-authorized VM resource ID -> VM managed identity downloads files -> checksum and version/commit validation -> version-specific release directory -> atomic current symlink switch -> HTTP/health/version checks -> rollback to previous symlink if any post-switch check fails.

## Monitoring path
Blackbox Exporter probes the actual Nginx web root over loopback. Node Exporter provides Linux host metrics. Prometheus scrapes both and evaluates recording/alert rules. Grafana OSS reads Prometheus and serves the provisioned RoomWise SRE dashboard over 127.0.0.1:3000.

## Security boundaries
- NSG inbound: SSH TCP/22 only from the approved source CIDR.
- Nginx, Prometheus, Grafana, Node Exporter and Blackbox Exporter bind to loopback.
- Access application and Grafana using an SSH tunnel; do not open ports 80, 3000, 9090, 9100 or 9115 publicly.
- GitHub PR jobs have no Azure login permission. Only the master deployment job requests an OIDC token.
- The trainer creates/configures OIDC federation and role assignments. The VM identity is supplied and attached, not created or assigned permissions by this Terraform.
- Release Blob container remains private. State and secrets remain outside Git.

## Operational limitations to disclose
- The app has no server-side booking transactions. Do not invent booking transaction error rates or distributed traces.
- The HTTP probe is co-located on the VM. If the VM itself fails, Prometheus and the probe fail together; an Azure platform metric or approved external probe is needed to see that outage independently.
- The 99% SLO is a demonstration objective over observed probe samples, not a claim of global internet availability.
- Docker is optional in the brief and is not required for this static Nginx deployment.
