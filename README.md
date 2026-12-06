# Enterprise Intelligence Hub — Azure Infrastructure

**Infrastructure as Code, cloud deployment, security and observability**

JUNIA ISEN · Cloud Computing Final Project · Group 3 · December 2026

[Live application](https://ca-ai-299637307.kindcliff-0cf35d3f.francecentral.azurecontainerapps.io) · [Application repository](https://github.com/junia-cloud-intelligence/enterprise-ai-app) · [Full technical delivery report (PDF)](docs/Enterprise_Intelligence_Hub_Group_3_GitHub_Report.pdf) · [Terraform CI](https://github.com/junia-cloud-intelligence/enterprise-ai-infrastructure/actions)

The public report and repositories omit the demo access code. It is included in the report submitted via JUNIA Learning.

## Project overview and deployed architecture

Enterprise Intelligence Hub is an agentic AI application for business analytics and document intelligence. Its web portal enables users to ask questions about structured sales data and policy PDFs through SQL RAG, Document RAG and Hybrid RAG. The infrastructure is designed to demonstrate a complete, secured, reproducible cloud deployment under the Azure for Students subscription, using managed services, two compute workloads, Terraform and GitHub Actions.

The solution is deployed in **France Central** under `rg-enterprise-ai-prod`. A public Container App serves FastAPI and the frontend. A separate Container Apps Job reads raw Blob inputs and stores relational and vector data in Azure SQL. Azure Container Registry stores both Docker images. Managed identities access Azure services and Key Vault supplies runtime secrets. Azure Monitor, Log Analytics and Application Insights provide centralized observability. Terraform state is stored in a separate private Blob container.

![Deployed Azure architecture](docs/figures/as-built-architecture.svg)

[Editable Draw.io architecture](docs/figures/as-built-architecture.drawio) · [Full technical report](docs/Enterprise_Intelligence_Hub_Group_3_GitHub_Report.pdf)

App Service was considered as a separate frontend and its optional configuration remains in the code. F1 quota requests in France Central and Germany West Central were unsuccessful, so it was disabled. The deployed web/API Container App and separate ETL Job are the two compute components with different purposes. No paid App Service fallback was provisioned.

## 1. Storage design

Two application storage solutions are used: object storage for source files and a relational database for analytics, native vectors and ingestion metadata. A dedicated storage account holds infrastructure state independently of the workload.

| Service | Deployment and purpose |
|---|---|
| Azure Blob Storage | `juniaaiprod299637307`, Standard StorageV2, Hot tier, locally redundant storage (LRS). |
| Azure SQL Database | `enterprise_ai` on `sql-junia-ai-299637307`, General Purpose serverless Gen5, 0.5–2 vCores, maximum 32 GB, local backup redundancy. |
| Terraform state storage | Separate private Blob account/container (`tfstate`), Entra authentication and state locking. |
| Azure Container Registry | `juniaaiacr299637307`, Basic tier, two Linux image repositories. |

### Blob containers and lifecycle

| Container / rule | Function |
|---|---|
| `raw` | Original AdventureWorks CSV and three policy PDFs. Worker has scoped read access. |
| `processed` | Reserved for future intermediate outputs. |
| `temporary` | Reserved for transient files. |
| `raw/archive/` | Move to Cool after 30 days without modification. |
| Temporary objects | Delete after 7 days. |
| Old versions and snapshots | Expire after 14 days. |
| Recovery | Blob/container soft delete for 7 days and Blob versioning. |

Hot storage was selected for frequent demonstration access; Cool tiering reduces the cost of older archived data. LRS is economical for reproducible coursework data but does not provide regional disaster recovery. HTTPS, minimum TLS 1.2, private containers, disabled anonymous/shared-key access and a restricted storage firewall protect the source data. The timed lifecycle transitions were not observed during the short project period.

Azure SQL holds sales lines, a read-only `sales_analytics` view, document chunks with `VECTOR(1536)` and an ingestion log. Native vector retrieval removes the need to operate a separate vector database. The SQL free offer is configured to pause on exhaustion; serverless auto-pause is set to 60 minutes. The ETL Job validates CSV and PDF inputs, creates embeddings, records digests and skips unchanged files. SQL and Blob endpoints are restricted by service-level rules, not private endpoints.

[Storage Terraform](terraform/storage.tf) · [Database Terraform](terraform/database.tf) · [Registry Terraform](terraform/registry.tf) · [Storage/database design notes](docs/storage-database-registry.md)

## 2. Compute design

| Configuration | Interactive application | ETL batch worker |
|---|---|---|
| Resource | `ca-ai-299637307` | `job-ai-299637307` |
| Hosting | Azure Container Apps Consumption | Container Apps Job / Consumption |
| CPU / memory | 0.5 vCPU / 1 GiB | 0.5 vCPU / 1 GiB |
| Execution | HTTP-driven, single revision, 0–1 replicas | Manual trigger, one parallel replica, one completion |
| Ingress | Public HTTPS, target port 8000 | None |
| Timeout / retry | HTTP request handling, app rate limiter | 600-second timeout, one retry |
| Docker image | `enterprise-ai-backend:581f5e8` | `enterprise-ai-worker:581f5e8` |

The interactive application scales to zero when idle, reducing compute usage for an intermittent demo. The ETL Job runs bounded processing batches and stops on completion. Both pull images from ACR using separate managed identities. Cold starts are possible, especially when Azure SQL is paused.

Container Apps was preferred to virtual machines (OS maintenance), AKS (cluster overhead) and individual container instances (less integrated web scaling/revisions). App Service remains an optional Linux F1 Node.js frontend proxy, disabled due to quota. Its unused managed identity is retained for the optional deployment path.

[Compute Terraform](terraform/compute.tf) · [Application Dockerfiles and deployment instructions](https://github.com/junia-cloud-intelligence/enterprise-ai-app)

## 3. Networking

The VNet `vnet-enterprise-ai` uses `10.0.0.0/16` in France Central. The application and data networks have separate NSGs.

| Subnet | Address range | Purpose |
|---|---|---|
| `snet-app` | `10.0.1.0/24` | Delegated to `Microsoft.App/environments`; Container Apps environment; Storage, SQL and Key Vault service endpoints. |
| `snet-data` | `10.0.2.0/24` | Reserved for future private endpoints; no private endpoint currently deployed. |

![Network architecture](docs/figures/as-built-network.svg)

[Editable Draw.io network diagram](docs/figures/as-built-network.drawio)

### Network security rules

| NSG / direction | Priority | Allowed or denied traffic |
|---|---:|---|
| nsg-app inbound | 100 | Allow application subnet internal traffic. |
| nsg-app inbound | 110 | Allow Azure Load Balancer TCP 30000–32767. |
| nsg-app inbound | 4000 | Deny remaining inbound traffic. |
| nsg-app outbound | 100 | Allow application subnet internal traffic. |
| nsg-app outbound | 110 | Allow Azure DNS 168.63.129.16, port 53. |
| nsg-app outbound | 120 | Allow HTTPS TCP 443. |
| nsg-app outbound | 130 | Allow SQL service tag TCP 1433. |
| nsg-app outbound | 140 | Allow reserved data subnet TCP 1433. |
| nsg-app outbound | 4000 | Deny remaining outbound traffic. |
| nsg-data inbound | 100 | Allow TCP 443/1433 from app subnet. |
| nsg-data inbound | 4000 | Deny remaining inbound traffic. |

The data subnet retains default outbound rules. The browser reaches managed HTTPS ingress rather than a public VM network interface. Backend SQL traffic uses TCP 1433 with the Proxy connection policy. The workloads access Key Vault, ACR, monitoring services and OpenAI over HTTPS; the worker reads Blob over HTTPS. Service endpoints associate traffic with the authorized subnet while the PaaS services retain their service endpoints outside the VNet. SQL/Blob/Key Vault firewalls restrict access; temporary operator exceptions support authorized setup. HTTPS egress remains broadly allowed rather than FQDN-restricted. Runtime connectivity was validated by the live application and ETL execution.

[Network Terraform](terraform/network.tf) · [Network design documentation](docs/network.md)

## 4. Cloud-native engineering and Infrastructure as Code

The application and infrastructure code are maintained in separate GitHub repositories. Terraform creates and configures the Azure foundation, data services, compute, identities, governance and monitoring. The production environment uses `terraform/environments/prod.tfvars`; operator-specific values are passed at runtime. The provider lock records AzureRM 4.81.0 and AzAPI 2.14.0.

| Terraform domain | Main files |
|---|---|
| Backend and providers | `backend.tf`, `providers.tf`, `versions.tf` |
| Resource group, network | `main.tf`, `network.tf` |
| Storage and database | `storage.tf`, `database.tf`, `data-variables.tf`, `data-outputs.tf` |
| Registry and compute | `registry.tf`, `compute.tf` |
| Identity and security | `identities.tf`, `key-vault.tf`, `workload-rbac.tf` |
| Governance and cost | `governance.tf`, `cost.tf` |
| Observability | `monitoring.tf`, `diagnostics.tf`, `alerts.tf`, `monitoring-dashboard.tf`, `dashboard/` |
| Production settings and outputs | `variables.tf`, `environments/prod.tfvars`, `outputs.tf` |

### Remote state and release management

The dedicated state account was bootstrapped separately as documented. Terraform stores state in a private `tfstate` Blob container, authenticates with Microsoft Entra and uses Blob leases for state locking. Versioning and seven-day soft deletion support recovery. A single authorized coordinator performs applies. Secrets, plan files and state files are not tracked as application source; a final Git history audit has not been independently repeated. Runtime secret values are populated outside Terraform state.

The released image tag is `581f5e8`, published to two ACR repositories. Builds, releases and execution are distinct steps; a reviewed commit tag identifies image content. Environment settings and backing services are externalized. The HTTP process is stateless with respect to durable data, binds to a port and supports disposable replicas, while ETL and SQL setup are separate bounded or one-off processes. Application and platform logs feed centralized monitoring. These practices implement core twelve-factor principles, not a claim of full production compliance.

### GitHub Actions and collaboration

Application CI installs dependencies, executes pytest and builds both Docker images. Infrastructure CI runs `terraform fmt` and `terraform validate` without accessing production state. Both run on pull requests and pushes to `main`. Feature branches and PR reviews were used; branch protection was configured with required reviews and checks, but final administrator bypass enforcement has not been independently rechecked. Continuous deployment is optional in the course brief and was not implemented. Releases are controlled manual operations after CI.

| Validation | Final observed result (6 December 2026) |
|---|---|
| Application CI #11 | Passed on `main`, commit `5f3db45`, 1m 45s. |
| Terraform CI #38 | Passed on `main`, commit `df50e36`, 20s. |
| Local application regression tests | 52 passed, one nonblocking deprecation warning. |
| Final monitoring Terraform apply | 0 added, 2 changed, 0 destroyed. |

[Application CI](https://github.com/junia-cloud-intelligence/enterprise-ai-app/actions) · [Terraform CI](https://github.com/junia-cloud-intelligence/enterprise-ai-infrastructure/actions) · [Terraform workflow](.github/workflows/terraform-ci.yml) · [Bootstrap instructions](docs/bootstrap.md)

## 5. Security and identity management

Microsoft Entra user-assigned managed identities separate application, worker and optional frontend privileges. Azure SDK and SQL access use tokens instead of passwords and ACR admin credentials. SQL permissions are granted independently of Azure resource RBAC.

| Principal | Scoped access |
|---|---|
| Backend identity | AcrPull at registry, Key Vault Secrets User at vault, SQL SELECT on `sales_analytics` and `document_chunks`. |
| Worker identity | AcrPull, Key Vault Secrets User, Blob Data Reader on `raw`, SQL SELECT/INSERT/DELETE on ingestion tables. |
| Optional frontend identity | Reserved; no direct data permissions. |
| Deployment operator | Scoped AcrPush, Blob Data Contributor, Key Vault Secrets Officer, Entra SQL administration and authorized deployment rights. |
| Authorized teammates | Azure Reader at project resource group, GitHub contribution/review access; no independent state apply. |

Azure Key Vault uses RBAC, network restrictions, soft deletion and purge protection. Two runtime secret names are configured: `openai-api-key` and `demo-access-code`. Their values are excluded from Git, Terraform variables and container images. ACR admin and Blob shared-key authentication are disabled, and SQL uses Entra-only authentication and TLS. Both backend and worker currently have vault-wide Secrets User access; finer per-secret isolation is a future improvement.

The application requires a demo access code in Azure mode for protected APIs and fails closed if access is not configured. Unauthorized `/api/overview` returned HTTP 401. SQL generation is validated against unsafe queries and backed by restricted database grants. Request length, history and rate limits reduce abuse. The application is an assessment demo rather than a production identity system.

[Managed identities](terraform/identities.tf) · [Key Vault](terraform/key-vault.tf) · [Workload RBAC](terraform/workload-rbac.tf) · [SQL grants](https://github.com/junia-cloud-intelligence/enterprise-ai-app/blob/main/database/workload-grants.sql)

## 6. Governance and cost management

Applicable project resources use consistent tags:

| Tag | Value |
|---|---|
| `owner` | `cloud-team` |
| `project` | `enterprise-ai` |
| `environment` | `prod` |

A custom audit-only Azure Policy and resource-group assignment check for missing required tags. Audit mode avoids blocking coursework deployment while surfacing gaps. Full compliance of every Azure-generated child resource has not been independently verified. An optional budget configuration exists in Terraform but is disabled; cost management relies on subscription limits, usage controls and Azure Cost Management.

The architecture minimizes cost through Consumption compute, serverless SQL with the configured free offer, Basic ACR, LRS storage and bounded monitoring volume. App Service is not deployed. The illustrative 30-day low-traffic estimate in the report is **€7.26 before alert evaluation, egress, taxes and external OpenAI usage**. This is a planning subtotal, not a bill or a guarantee. Free allowances are conditional, alert charges were not fully priced, and workspace ingestion caps are not spending caps. See the [full report](docs/Enterprise_Intelligence_Hub_Group_3_GitHub_Report.pdf) for assumptions and [Azure pricing calculator](https://azure.microsoft.com/pricing/calculator/) for current estimates.

[Policy Terraform](terraform/governance.tf) · [Optional budget Terraform](terraform/cost.tf)

## 7. Monitoring and observability

| Service | Configuration |
|---|---|
| Log Analytics | `law-enterprise-ai-299637307`, PerGB2018, 30-day retention, 0.5 GB daily ingestion cap. |
| Application Insights | `appi-enterprise-ai-299637307`, workspace-based, application telemetry via OpenTelemetry. |
| Storage diagnostics | StorageRead, StorageWrite, StorageDelete and Transaction metrics exported to Log Analytics. |
| Action group | `ag-enterprise-ai-team`, team email action group. |
| Shared dashboard | `enterprise-ai-operations`, native charts for failed requests, response time and request volume. |

OpenTelemetry instruments FastAPI, routing, SQL/document retrieval, answer generation and ETL. Exception types are recorded without exception message contents. Application Insights recorded 22 requests, 6 failed requests and average response time of 1.16 seconds during the six-hour observation window on 6 December 2026. Failed requests are not necessarily HTTP 5xx responses; the exact status breakdown was not checked.

![Live Application Insights metrics](docs/figures/azure-monitoring.png)

The initial dashboard chart schema required correction. Native Azure charts were pinned to the existing shared dashboard, broken charts removed and the exported configuration parameterized and synchronized in Terraform. The final apply succeeded; post-apply chart rendering has not been independently rechecked.

![Shared operations dashboard](docs/figures/azure-operations-dashboard.png)

### Alert rules

All three scheduled log-search rules were verified enabled in Azure Portal, target the project Log Analytics workspace and reference the action group. Evaluation is every five minutes with warning severity.

| Rule | Threshold and window |
|---|---|
| API 5xx error rate | >5% in 10 minutes, at least 20 requests. |
| Application exceptions | >0 in 10 minutes. |
| API response latency | P95 >2,000 ms in 15 minutes, at least 20 requests. |

Live query outputs, storage log delivery and actual alert notification delivery have not been independently exercised. The KQL query templates document request volume, errors, latency and exploratory ETL activity.

[Monitoring Terraform](terraform/monitoring.tf) · [Alert rules](terraform/alerts.tf) · [Storage diagnostics](terraform/diagnostics.tf) · [Dashboard Terraform](terraform/monitoring-dashboard.tf) · [KQL queries](docs/monitoring-dashboard-queries.md) · [Observability implementation](docs/observability-implementation.md)

## Repository structure

```text
enterprise-ai-infrastructure/
├── terraform/                # Domain-specific IaC files
│   ├── environments/         # Production configuration
│   └── dashboard/            # Parameterized dashboard JSON template
├── bootstrap/                # Remote state bootstrap
├── docs/                     # Technical report and implementation notes
│   ├── figures/              # Architecture/network diagrams and evidence
│   └── diagrams/             # Supporting network diagrams
└── .github/workflows/        # Terraform CI
```

## Redeploy from scratch (Windows CMD, authorized coordinator)

Use the reviewed app and infrastructure main branches. Confirm Azure for Students quota and credits. The following order is intentional: ACR must exist before publishing the two images, and the database schema, managed identities, data and vault values must be ready before starting compute. Never run multiple applies on the shared state. Do not execute bootstrap on the existing project.

1. Authenticate `az login`, select the authorized subscription and register Microsoft.Network, Microsoft.Storage, Microsoft.Sql, Microsoft.ContainerRegistry, Microsoft.ManagedIdentity, Microsoft.KeyVault, Microsoft.OperationalInsights, Microsoft.Insights, Microsoft.Portal, Microsoft.App and (only for optional frontend) Microsoft.Web. Confirm registration. For a new environment only, run `bootstrap\bootstrap.cmd <unique-state-account>` from the repository root, follow its instructions for the private tfstate container and update backend.tf. Use a unique numeric `TF_VAR_name_suffix` for a new deployment and ensure SQL identity names in the grants script match it.
2. From the infrastructure `terraform` directory set nonsecret operator variables in CMD (use a single `%i` in interactive CMD):

```cmd
for /f "delims=" %i in ('az account show --query id -o tsv') do set "ARM_SUBSCRIPTION_ID=%i"
for /f "delims=" %i in ('az ad signed-in-user show --query id -o tsv') do set "TF_VAR_operator_object_id=%i"
for /f "delims=" %i in ('az ad signed-in-user show --query userPrincipalName -o tsv') do set "TF_VAR_operator_login=%i"
for /f "delims=" %i in ('curl.exe -fsS https://api.ipify.org') do set "TF_VAR_operator_public_ip=%i"
set "TF_VAR_release_image_tag=581f5e8"
rem Historical release tag for current registry only; replace for a newly built release.
set "TF_VAR_enable_app_service=false"
terraform init
terraform fmt -check -recursive
terraform validate
```

3. For a fresh deployment, create foundations first with a reviewed targeted plan (bootstrap dependency ordering only; follow with a full plan):

```cmd
terraform plan -var-file=environments/prod.tfvars -target=azurerm_container_registry.main -target=azurerm_role_assignment.operator_acr_push -target=azapi_resource.free_database -target=azurerm_mssql_virtual_network_rule.app -target=azurerm_mssql_firewall_rule.operator -target=azurerm_storage_management_policy.app -target=azurerm_role_assignment.operator_blob -target=azurerm_user_assigned_identity.workload -target=azurerm_key_vault.main -target=azurerm_role_assignment.operator_vault_secrets -target=azurerm_role_assignment.workload_acr_pull -target=azurerm_role_assignment.llm_secret_read -target=azurerm_role_assignment.worker_raw_read -out=foundation.tfplan
```

Review and apply that saved plan only when correct. Check storage containers exist and RBAC has propagated. Review the [application README](https://github.com/junia-cloud-intelligence/enterprise-ai-app) for image build and seed data steps. Set the release tag to the reviewed commit actually built if rebuilding, and use your actual ACR name. The existing release images use tag 581f5e8. Do not use the historical tag for different content. Populate the vault secrets `openai-api-key` and `demo-access-code` through an authorized data-plane operation; never place their values in Terraform or Git. Initialize SQL schema then workload grants and upload raw CSV/PDF files as described in the app README.

4. From the infrastructure Terraform directory generate a full plan. Review the resources, cost and changes before apply:

```cmd
terraform plan -var-file=environments/prod.tfvars -out=release.tfplan
terraform apply release.tfplan
terraform output public_app_url
```

Do not apply an old plan after state changes. A full plan after deployment should show no unexpected resource changes; diagnostic destination type may show provider readback drift, which must be reviewed. App Service may be enabled later by setting `TF_VAR_enable_app_service=true` only when quota permits; then package/deploy the Node frontend from the application repository using its ZIP deployment mechanism, verifying authentication and routing.

5. Run the ETL once and check execution status:

```cmd
az containerapp job start -g rg-enterprise-ai-prod -n job-ai-299637307
az containerapp job execution list -g rg-enterprise-ai-prod -n job-ai-299637307 -o table
```

For a different name suffix, use the actual job name from Terraform output. Test the public UI using the demo code, SQL, document and hybrid questions, and HTTP 401 without a code. Inspect the Azure Monitor dashboard, logs and three enabled alert rules. Save real screenshots, not secret values. See [monitoring queries](docs/monitoring-dashboard-queries.md) and [observability handover](docs/observability-implementation.md).

## Verification and known limitations

The deployed dashboard, SQL RAG, Document RAG and Hybrid RAG were tested successfully. The cloud ETL execution `job-ai-299637307-om658il` succeeded on 6 December 2026. The public API rejected unauthenticated overview requests with HTTP 401. Final application and infrastructure CI runs passed.

The clean-environment deployment sequence is documented but has not been independently rehearsed from an empty subscription. The cloud job ran on previously ingested data. Other limitations include cold starts, the reserved data subnet without private endpoints, broad HTTPS egress, vault-wide secret read permissions, manual release (no CD), optional budget disabled, untested alert notifications and recurring storage diagnostics readback differences. Review any future plan for unexpected changes.

## Teardown

After assessment and explicit team approval, with the same variables (including release tag and App Service toggle), run `terraform plan -destroy -var-file=environments/prod.tfvars -out=destroy.tfplan`, inspect scope, then `terraform apply destroy.tfplan`. Verify actual billing/resource inventory, retain remote state until cleanup is confirmed, and revoke external credentials separately. Never delete the state account to initiate teardown. Key Vault purge protection may prevent immediate name reuse. Do not tear down the current demo before assessment.

## Project documentation and team

- [Final technical delivery report (PDF)](docs/Enterprise_Intelligence_Hub_Group_3_GitHub_Report.pdf) — authoritative final report, including actual deployment, evidence, limitations and handover.
- [Supporting Markdown report](docs/delivery-report.md) — earlier project delivery notes; the final PDF supersedes earlier status statements.
- [Application README](https://github.com/junia-cloud-intelligence/enterprise-ai-app) — AI workflows, data pipeline, local development and application release.

Group 3 — Fahad Farrukh, Ali Alaffi, Carol Jeffri J Antony Jayaraj and Esther Opokua Gyakari.
