# Enterprise AI Infrastructure

Terraform infrastructure for the JUNIA Enterprise AI project. Batch 1 contains the existing remote-state backend, project resource group, network, two subnets, network security groups and infrastructure CI. Storage, SQL, registry, compute, identity, governance and monitoring are subsequent work, not deployed by this batch.

## Windows CMD: initialize and preview

From the repository root, run `az login` if needed. Set `ARM_SUBSCRIPTION_ID` from the active Azure subscription (not a secret). Ensure `Microsoft.Network` and `Microsoft.App` resource providers are registered. For a new environment only, see `bootstrap/bootstrap.cmd` and update `terraform/backend.tf` to the new storage account name. Keep the existing state account for this project.

```cmd
for /f "delims=" %i in ('az account show --query id -o tsv') do set "ARM_SUBSCRIPTION_ID=%i"
cd terraform
terraform init
terraform fmt -recursive
terraform validate
terraform plan -var-file=environments/prod.tfvars
```

Review before any `terraform apply`. Do not commit state, plans, credentials or sensitive variables. Commit the generated provider lock file. The prod environment file contains only nonsecret values. Only the technical lead applies the shared state; teammates contribute via PRs.

## Network design

The dedicated application subnet is delegated to Container Apps and has Storage, SQL and Key Vault service endpoints. The data subnet is reserved for a future private endpoint; its NSG restricts inbound connections from the application subnet to ports 443 and 1433. Service endpoints do not themselves make a service private; later firewall rules must authorize the subnet. App NSG allows platform intra-subnet communication and load balancer probes, outbound DNS, HTTPS and SQL. HTTPS egress is intentionally broad because the external OpenAI API and platform dependencies need it; no claim of FQDN-based filtering. SQL is planned with Proxy connection policy. The external Container Apps ingress bypasses subnet inbound NSG, so it will be controlled separately at the application ingress. Rules must be verified against actual workload behavior after deployment.

## Cost and cleanup

This network-only batch has no standalone VNet/subnet/NSG charges. The existing remote state incurs storage and transaction charges. Future services may be billable. No billable endpoint, NAT gateway, firewall, registry or compute is created by this batch. After final assessment and approval, use `terraform plan -destroy -var-file=environments/prod.tfvars` and review before destruction. Retain the state account until all infrastructure cleanup is confirmed.

---

## Monitoring, Observability and Network Documentation

### Application Telemetry

- Integrated Azure Monitor OpenTelemetry instrumentation into the application.
- Added telemetry spans for RAG orchestration and ETL execution.
- Implemented exception tracking while avoiding the capture of sensitive exception messages.
- Added telemetry, operational and security regression tests.

### Azure Monitoring and Alerting

The monitoring infrastructure includes:

- Log Analytics Workspace.
- Application Insights.
- Azure Storage diagnostic settings.
- Azure Monitor Action Group.
- HTTP 5xx error alert.
- API latency alert.
- Application exceptions alert.
- Azure Portal monitoring dashboard.

### Network Architecture Diagram

The network architecture diagram is available in three formats:

- Editable source: `docs/diagrams/network-architecture.drawio`
- SVG export: `docs/diagrams/network-architecture.svg`
- PNG export: `docs/diagrams/network-architecture.png`

### Additional Documentation

- `docs/monitoring.md`
- `docs/network.md`
- `docs/observability-implementation.md`
- `docs/monitoring-dashboard-queries.md`
- `docs/evidence/monitoring/README.md`

### Validation and Verification

- Application regression and security test suite: 30 tests passed, 1 warning.
- Terraform formatting check completed.
- Terraform validation passed.
- Network architecture diagram exported in editable and image formats.

**Operational verification:** Live Azure telemetry ingestion, alert notification delivery, dashboard rendering and deployed network validation remain subject to infrastructure deployment and verification.
