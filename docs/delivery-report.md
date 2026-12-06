# Enterprise Intelligence Hub — Technical Delivery Report

**JUNIA ISEN | Cloud Computing final project | December 2026**  
**Group 3:** Fahad Farrukh, Ali Alaffi, Carol Jeffri J Antony Jayaraj, Esther Opokua Gyakari  
Deployment evidence: 6 December 2026.

**Public application:** [https://ca-ai-299637307.kindcliff-0cf35d3f.francecentral.azurecontainerapps.io](https://ca-ai-299637307.kindcliff-0cf35d3f.francecentral.azurecontainerapps.io)  
[Full technical delivery report (PDF)](Enterprise_Intelligence_Hub_Group_3_GitHub_Report.pdf) · [Application repository](https://github.com/junia-cloud-intelligence/enterprise-ai-app) · [Infrastructure README](../README.md)

This public GitHub version omits the demo access code for security. The code is included in the report submitted via JUNIA Learning. The final PDF is the primary delivery report; this Markdown version provides the technical explanations and source links in a format readable directly on GitHub.

The live web application and separate ETL job were tested successfully on Azure Container Apps in France Central. The final infrastructure configuration was applied successfully, and both repositories passed their final CI runs on `main` on 6 December 2026. A separate App Service frontend was prepared but not deployed because F1 quota was unavailable. The deployed application serves its frontend directly from the Container App.

## 1. Context and objectives

The Enterprise Intelligence Hub is an agentic AI application that allows users to communicate with enterprise data through natural-language questions. Instead of writing SQL queries or manually searching company documents, a user can ask the AI Copilot to analyse business performance, retrieve policy information or combine both sources. The portal presents generated answers, charts, query results and document references in a single interface.

Azure SQL holds a historical AdventureWorks sales sample, including product, category, territory, quantity, unit price and gross revenue. Azure Blob Storage holds the original CSV and synthetic return, warranty and shipping policy PDFs. A separate ETL worker extracts and indexes the document content in Azure SQL alongside the relational data. Neither the sample nor the synthetic policies contains confidential company data.

The objective is a reproducible, secured and low-cost Azure deployment rather than only an AI prototype. The project demonstrates object and database storage, two distinct compute workloads, segmented networking, Terraform infrastructure as code, CI, managed identities, governance and monitoring.

### Application workflow

The FastAPI backend uses LangGraph for intent routing and orchestration. The HTML, CSS and JavaScript frontend uses Chart.js. The application has four workspaces: Command Center, AI Copilot, Knowledge Base and Semantic Warehouse.

```mermaid
flowchart LR
    U[User question] --> A[AI agent]
    A --> S[SQL RAG]
    A --> D[Document RAG]
    S --> Q[(Azure SQL)]
    D --> V[Indexed PDF chunks]
    V --> Q
    B[Azure Blob Storage] --> E[ETL job]
    E --> Q
    Q --> R[Response and evidence]
    R --> P[Portal and charts]
```

SQL RAG generates a read-only query against the allowed analytics schema, validates it and returns executed rows, charts where appropriate, and an explanation. Document RAG embeds the question using `text-embedding-3-small` and retrieves similar indexed PDF chunks from Azure SQL using vector distance. Each retrieved excerpt carries a filename and page reference. Hybrid RAG invokes both retrieval paths and combines their evidence. Generation uses `gpt-4o-mini` through the external OpenAI API, not Azure OpenAI.

![Live Command Center](figures/live-business-dashboard.png)

The observed dashboard contained 500 sales lines, 1,078 units, 170 products, four categories and ten sales territories. The gross revenue value was 455,377 rounded, before discounts, tax and freight. Sales lines represent line items, not distinct customer orders.

## 2. Architecture overview

![Deployed architecture](figures/as-built-architecture.svg)

[Editable architecture diagram](figures/as-built-architecture.drawio). The browser reaches managed HTTPS ingress on the FastAPI Container App. The same image serves the dashboard and chatbot static assets. SQL RAG generates guarded read-only queries; document RAG uses native SQL vector retrieval; hybrid RAG combines both. OpenAI provides generation and embeddings via runtime Key Vault retrieval. A separately built, manually triggered Container Apps Job reads raw Blob inputs and writes the database. ACR stores both images. Azure Monitor receives application and platform telemetry. App Service is an optional dedicated frontend, not part of the deployed path.

The architecture uses independently built application and worker images stored in Basic ACR, a private state storage account, managed identities for Azure access, and a centralized monitoring workspace. A VM-based architecture would require operating-system maintenance; a Kubernetes cluster would add orchestration overhead. Container Apps Consumption supports low-volume interactive workloads and bounded batch processing without maintaining a VM or cluster. The optional App Service frontend was retained in the code but disabled in the actual deployment.

## 3. Storage design

| Store | Configuration and rationale |
|---|---|
| Blob object storage | Standard StorageV2, Hot, LRS; private raw, processed and temporary containers. The worker reads raw only; other containers are reserved. |
| Lifecycle | Archive files under raw/archive/ move to Cool after 30 days; temporary objects expire after 7 days; old versions/snapshots after 14 days. Seven-day blob/container soft delete and versioning support recovery. Actual timed transitions were not observed. |
| Azure SQL | General Purpose serverless Gen5, 0.5–2 vCores, 32 GB maximum, local backup redundancy; free offer with pause on exhaustion configured. Stores sales, analytics view, document chunks with VECTOR(1536) and ingestion history. |
| State storage | Separate private LRS blob container with Entra access, lease-based locking, versioning and seven-day soft delete. Bootstrap is documented and excluded from normal workload teardown. |

### Data ingestion and database design

The raw container holds the generated AdventureWorks CSV and three policy PDFs. The processed and temporary containers are available for staging, although the current pipeline writes transformed records directly into SQL. LRS limits cost for reproducible coursework data, but cannot provide regional disaster recovery. SQL provides relational and vector data in one service, avoiding a separate vector database. Public endpoints are restricted by service-level rules, not anonymous access. The initial operator IP exception remains for administration; remove it only with an authorized alternative access path.

The SQL database uses a 60-minute inactivity auto-pause and stores relational sales data, a read-only `sales_analytics` view, `document_chunks` with 1,536-dimensional embeddings, and `ingestion_log` for tracking input files. The pipeline builds the sample from six AdventureWorks tables, validates required fields, dates, positive quantities and duplicate identifiers, and extracts and chunks PDF text by page. It hashes the file together with embedding configuration to skip unchanged inputs. Changed rows are replaced by identifier and changed document chunks by source. Full reconciliation of records removed from a source CSV is not guaranteed.

Initial ingestion produced 500 sales lines, three PDF chunks and four log records. Repeated execution skipped unchanged inputs, and the cloud ETL job succeeded. The latter was not an empty-database ingestion rehearsal.

Source: [Storage Terraform](../terraform/storage.tf) · [Database Terraform](../terraform/database.tf) · [Storage and database documentation](storage-database-registry.md) · [ETL source](https://github.com/junia-cloud-intelligence/enterprise-ai-app/tree/main/pipelines)

## 4. Compute design

| Deployed workload | Configuration |
|---|---|
| Container App ca-ai-299637307 | Consumption; 0.5 vCPU / 1 GiB; 0–1 replicas; single revision; HTTPS ingress, target port 8000. Hosts web UI and API. |
| Job job-ai-299637307 | Consumption; 0.5 vCPU / 1 GiB; manual trigger; one completion and one parallel replica; 600-second timeout and one retry. No public ingress. |
| Optional App Service | Linux F1, Node.js frontend proxy; disabled in the default deployment due to quota. |

The web component responds to interactive requests and scales to zero when idle; the separate ETL component runs bounded batches and terminates. This implements two compute components with distinct roles. Both use managed identity image pulls from ACR. App Service would allow independent frontend releases, but quota requests in France Central and Germany West Central were unsuccessful. A VM would impose OS maintenance; AKS would add unnecessary cluster overhead; simple container instances lack the same integrated HTTP scaling and revision workflow. Cold starts are accepted for low usage.

The deployed release uses image tag `581f5e8` for both `enterprise-ai-backend` and `enterprise-ai-worker`. ACR admin credentials are disabled; the workloads use their own managed identities to pull images. The worker's successful cloud execution confirms that the image, managed identity and required data paths work together. The live app's zero-to-one replica range and SQL serverless auto-pause reduce idle consumption, but introduce cold-start delays.

[Compute Terraform](../terraform/compute.tf) · [Registry Terraform](../terraform/registry.tf) · [France Central F1 quota evidence](figures/quota-france-central.png) · [Germany West Central quota evidence](figures/quota-germany-west-central.png)

## 5. Network design

![Deployed network](figures/as-built-network.svg)

[Editable network diagram](figures/as-built-network.drawio). France Central VNet 10.0.0.0/16 has snet-app 10.0.1.0/24 (delegated to Microsoft.App/environments; Storage, SQL and Key Vault endpoints) and snet-data 10.0.2.0/24 (reserved; no private endpoints). Each subnet has an NSG. Managed HTTPS ingress provides the public entry point.

| NSG | Priority / direction | Traffic |
|---|---|---|
| nsg-app | 100, 110, 4000 inbound | Allow same subnet; Azure Load Balancer TCP 30000–32767; deny other inbound. |
| nsg-app | 100, 110, 120 outbound | Same subnet; Azure DNS 168.63.129.16:53; TCP 443 outbound for registry, service and model APIs. |
| nsg-app | 130, 140, 4000 outbound | SQL service tag TCP 1433; reserved data subnet TCP 1433; deny remaining outbound. |
| nsg-data | 100, 4000 inbound | TCP 443/1433 from app subnet; deny remaining inbound. |

Browser → managed ingress → FastAPI; backend → SQL via TCP 1433 (Proxy), vault and OpenAI via HTTPS; worker → Blob and vault via HTTPS, SQL via TCP 1433. HTTPS egress is broad rather than an FQDN allowlist. Service endpoints do not create private IP addresses for the PaaS services. Actual authenticated dashboard, model calls and cloud ETL validate key runtime paths.

The VNet and both NSG associations were created in the initial eight-resource Terraform deployment. PaaS endpoints remain outside the VNet subnet boundary; service endpoints and service firewalls authorize the application subnet without allocating private endpoint IP addresses. The data subnet remains reserved. The public entry point is the managed Container Apps HTTPS ingress, rather than a directly exposed container or VM port. Internal platform traffic and Azure Load Balancer probes are permitted as needed; the application reaches SQL through the Proxy connection policy on TCP 1433, and uses HTTPS for storage, Key Vault, registry, telemetry and OpenAI. The data NSG retains default outbound rules. The successful interactive and ETL tests confirm functional connectivity, not a penetration test.

[Network Terraform](../terraform/network.tf) · [Network design notes](network.md)

## 6. Cloud-native engineering

- Separate [application repository](https://github.com/junia-cloud-intelligence/enterprise-ai-app) and [infrastructure repository](https://github.com/junia-cloud-intelligence/enterprise-ai-infrastructure). Main branch protection was configured with required reviews and CI checks. Feature branches and pull requests were used for collaboration. Final administrator bypass enforcement was not independently rechecked; successful CI results do not prove every merge was gated by approval and tests.
- Application CI runs pytest and Docker builds; local tests passed 52/52 after merge. Infrastructure CI runs Terraform format/validation without using shared state. Manual coordinator-led release; CD is optional in the brief and was not implemented.
- Terraform organizes domains in separate files, uses prod variables and a remote state backend with locking. Provider lock versions observed: AzureRM 4.81.0, AzAPI 2.14.0. Plans/state and secrets are excluded from Git. The state listed 43 managed resources (plus one data source) after the partial compute apply.
- Twelve-factor practices: tracked source and dependency manifests, runtime environment configuration, managed backing services, immutable release tags, separation of build/release/run, stateless HTTP processes, port binding, bounded worker, stdout/platform telemetry, local/cloud configuration parity and one-off administration. Limitations include a single-process request limiter, cold starts and manual release.
- Release image tag `581f5e8` (reviewed application PR #1, merge commit `ff690fa`). ACR repositories: enterprise-ai-backend and enterprise-ai-worker. Both images pushed successfully; no model keys embedded in images. The final documentation-only changes do not require new images.

### Continuous integration and release validation

| Workflow | Final successful run on 6 December 2026 | Duration |
|---|---|---:|
| [Application CI](https://github.com/junia-cloud-intelligence/enterprise-ai-app/actions) | #11, main commit `5f3db45` | 1 min 45 sec |
| [Terraform CI](https://github.com/junia-cloud-intelligence/enterprise-ai-infrastructure/actions) | #38, main commit `df50e36` | 20 sec |
| Local pytest suite | 52 passed, one deprecation warning | 3.98 sec on final documented run |

The application workflow installs Python dependencies, runs pytest and builds the two Docker images. Terraform CI validates formatting and configuration without connecting to production state. The final pull-request runs (#10 application, #37 Terraform) also passed. CD was optional and was not implemented; the authorized operator publishes reviewed images and applies a reviewed Terraform plan. Documentation-only changes do not require new container images.

[Application CI evidence](figures/ci-application.png) · [Infrastructure CI evidence](figures/ci-infrastructure.png) · [Application merge](figures/application-merged.png) · [Compute merge](figures/compute-merged.png). The final run screenshots are included in the PDF.

### Infrastructure as code and runtime configuration

Terraform separates network, database, storage, registry, compute, identity, RBAC, governance and monitoring into domain-specific files. The production environment uses `environments/prod.tfvars`; the subscription and operator-specific values are provided at runtime. The separate private `tfstate` Blob container uses Entra authentication and Blob leases for state locking, with versioning and seven-day soft deletion. The state account was bootstrapped separately and the bootstrap is documented. Only one authorized operator performs applies against the shared state. The final monitoring apply completed with zero resources added, two changed and zero destroyed.

The application separates configuration from source and uses managed backing services for persistent data. Dependencies and code are versioned, releases use commit-tagged container images, and the web process binds to a port without depending on durable local storage. The separate batch workload handles ingestion. Logs are collected in Azure Monitor and initialization/grants are explicit administrative processes. Local and Azure modes use the same codebase with different backing configurations. Runtime secret values are deliberately excluded from Terraform state and Git.

[Terraform configuration](../terraform/) · [Remote backend](../terraform/backend.tf) · [Bootstrap instructions](bootstrap.md)

## 7. Security, governance and monitoring

| Principal | Scope and permissions |
|---|---|
| Backend managed identity | ACR AcrPull; vault Secrets User; SQL SELECT on sales_analytics and document_chunks only. |
| Worker managed identity | ACR AcrPull; vault Secrets User; Blob Data Reader on raw; SQL SELECT/INSERT/DELETE on sales, document_chunks and ingestion_log. |
| Frontend identity | Provisioned for optional frontend, no direct data access. |
| Deployment operator | Scoped Blob Data Contributor, AcrPush, Key Vault Secrets Officer; Entra SQL administration. Subscription/project administrative privileges used for controlled deployment. |
| Teammates | Reader on the project resource group, GitHub collaboration via review; no independent state apply. |

### Identity, access control and secret management

Vault has RBAC, network rules, soft delete and purge protection. Secrets `openai-api-key` and `demo-access-code` were created directly as runtime data, not Terraform values. Entra-only SQL, disabled storage shared-key access and disabled ACR admin credentials reduce static secret exposure. Application endpoints require access in Azure mode even if a token is missing; a live unauthenticated overview request returned HTTP 401. Secret values must remain private. Backend and worker currently have vault-wide Secrets User access; finer per-secret scope is a future improvement.

![Enabled secret names only](figures/key-vault-secrets.png)

The backend validates model-generated SQL before execution and the SQL identity can only read the permitted view and document table. The API fails closed when Azure-mode access protection is not configured. Request size and conversation history are bounded; rate limiting is local to the application process. These controls are appropriate for the demonstration but do not replace distributed quotas, stronger user authentication or an independent security audit.

[Identities](../terraform/identities.tf) · [RBAC](../terraform/workload-rbac.tf) · [Key Vault](../terraform/key-vault.tf) · [SQL grants](https://github.com/junia-cloud-intelligence/enterprise-ai-app/blob/main/database/workload-grants.sql)

### Governance

Mandatory project tags are owner=cloud-team, project=enterprise-ai, environment=prod on applicable Terraform resources. The audit-only tag policy definition and resource-group assignment are deployed; full compliance of all Azure-generated child resources is not yet demonstrated. Optional budget alerts remain disabled.

The policy audits missing tags instead of blocking the deployment. The optional budget is disabled; the team uses subscription credit and cost monitoring instead. [Policy Terraform](../terraform/governance.tf) · [Budget configuration](../terraform/cost.tf)

### Monitoring and observability

Application Insights, Log Analytics (0.5 GB daily quota), Blob diagnostic export, email action group and Azure Portal dashboard enterprise-ai-operations were created successfully. The three enabled scheduled log query alerts run every five minutes:

| Alert | Threshold |
|---|---|
| API 5xx | Over 5% in 10 minutes, at least 20 requests |
| API exceptions | Above zero in 10 minutes |
| API latency | p95 above 2,000 ms in 15 minutes, at least 20 requests |

All three scheduled rules were verified enabled in Azure Portal on 6 December 2026 and use warning severity. They target the Log Analytics workspace and reference the team email action group. Query validation was deferred at creation. Native Application Insights charts show live telemetry and the shared dashboard was repaired using three native chart tiles; the exported configuration is included in Terraform. Alert notification delivery and live KQL results have not been independently verified. See [monitoring documentation](monitoring.md), [dashboard queries](monitoring-dashboard-queries.md) and [observability handover](observability-implementation.md).

**Live Azure monitoring evidence (6 December 2026):** the six-hour Application Insights overview recorded 22 server requests, 6 failed requests and average response time of 1.16 seconds. The failure count is not equivalent to a 5xx count; status-code breakdown and alert delivery were not verified. The native metrics were pinned to the existing shared dashboard and the old broken tiles removed. The portal export contains all three native tiles. Terraform now uses the exported properties with parameterized Application Insights identifiers and map-form lenses/parts. The final `terraform apply monitoring-final.tfplan` successfully modified the shared dashboard and Blob diagnostic setting (0 added, 2 changed, 0 destroyed). The repaired charts were observed before that apply; post-apply chart rendering has not been independently retested.

OpenTelemetry instruments FastAPI, routing, SQL and document retrieval, response generation and ETL. Exception types are recorded without storing exception messages. The workspace uses 30-day retention; the daily ingestion quota limits volume rather than total spend. Blob diagnostics export StorageRead, StorageWrite and StorageDelete logs plus Transaction metrics. Storage log delivery and actual alert-trigger/notification delivery have not been independently tested. KQL query templates cover request volume, errors, latency and exploratory ETL activity.

[Monitoring Terraform](../terraform/monitoring.tf) · [Alert rules](../terraform/alerts.tf) · [Diagnostics](../terraform/diagnostics.tf) · [Dashboard Terraform](../terraform/monitoring-dashboard.tf)

![Live Application Insights metrics](figures/azure-monitoring.png)

![Repaired shared operations dashboard (visible tiles)](figures/azure-operations-dashboard.png) 

## 8. Monthly cost estimate

Illustrative France Central low-traffic scenario, 30 days; team's earlier EUR list-rate assumptions, not a quotation or actual bill. Prices and free grants depend on subscription and usage.

| Item | Assumption | Estimated EUR/month |
|---|---|---:|
| ACR Basic | €0.1519/day × 30 | 4.56 |
| Blob + state | 5 GB Hot LRS and light transactions | 0.15 |
| SQL | Within eligible free offer | 0 conditional |
| Container App + job | 20 combined active replica-hours and 10k requests, within shared free grants | 0 conditional |
| App Service | Not deployed | 0 |
| Key Vault | 10k standard operations | 0.03 |
| Monitor | 1 billable GB × €2.5158 | 2.52 |
| Subtotal | Before alert evaluation, egress, taxes and external model charges | **7.26** |

Alert evaluation is not free by assumption: add three times the current monthly five-minute log-alert rule price (and any additional signal/notification charges). The workspace daily cap is not a spending cap. Free SQL/Container Apps limits are subscription-shared; additional usage may cost more. The OpenAI account is billed separately. For 1,000 interactions with 2,000 aggregate input and 500 aggregate output tokens per interaction plus 1M embedding tokens, external cost is 2 × input price + 0.5 × output price + 1 × embedding price, using prices per million tokens. Verify actual usage in Cost Management. References: [Azure pricing calculator](https://azure.microsoft.com/pricing/calculator/), [Monitor](https://azure.microsoft.com/pricing/details/monitor/), [Container Apps](https://azure.microsoft.com/pricing/details/container-apps/), [SQL free offer](https://learn.microsoft.com/azure/azure-sql/database/free-tier), [OpenAI pricing](https://developers.openai.com/api/docs/pricing).

## 9. Validation, limitations and lessons

| Test | Result observed on 6 December |
|---|---|
| Local full regression suite | 52 passed; one PyMuPDF deprecation warning |
| Live sales dashboard | 500 sales lines, gross revenue 455,377 (rounded), 1,078 units, 170 products, 4 categories, 10 territories |
| SQL RAG | Top-five product revenue with chart and executed rows |
| Document RAG | 30-day return policy and 10-business-day refund rule with PDF evidence |
| Hybrid RAG | Combined SQL top-five result with return-policy evidence; dictionary-style presentation needs refinement |
| Cloud job | Execution job-ai-299637307-om658il Succeeded, 2026-12-06 17:51:40 UTC start |
| Unauthorized access | GET /api/overview returned HTTP 401 with Demo access code required |
| Monitoring | Live telemetry verified: 22 requests, 6 failed requests, 1.16 s average; shared chart export contains all three native tiles |
| Final infrastructure apply | 0 added, 2 changed, 0 destroyed; monitoring dashboard and Blob diagnostics updated |
| Final CI | Application #11 and Terraform #38 passed on main |
| Alert rules | All three verified enabled in Azure Portal |
| App Service | Not provisioned; F1 quota 0, requests unsuccessful |

![Live SQL RAG](figures/live-sql-rag.png)

![Live document RAG](figures/live-document-rag.png)

A successful ETL execution on already-ingested inputs demonstrates cloud execution, not a new full ingestion from empty storage. Further work includes an empty-environment redeployment rehearsal, alert notification test, tighter egress, per-secret RBAC, retries for SQL serverless cold starts, better hybrid answer rendering and distributed rate limiting. The deployment initially required registration of resource providers and correction of the portal dashboard JSON schema and replacement of broken chart tiles with native Azure charts. The team recovered a partially created policy via Terraform import rather than deleting it. No paid App Service fallback was used.

## 10. Annexes and handover

### Repository links and live demonstration

- [Live application](https://ca-ai-299637307.kindcliff-0cf35d3f.francecentral.azurecontainerapps.io)
- [Application repository and README](https://github.com/junia-cloud-intelligence/enterprise-ai-app)
- [Infrastructure repository and README](../README.md)
- [Full technical delivery report (PDF)](Enterprise_Intelligence_Hub_Group_3_GitHub_Report.pdf)
- [Bootstrap](bootstrap.md) · [Storage/database/registry](storage-database-registry.md) · [Network](network.md) · [Monitoring](monitoring.md)
- [Editable global architecture](figures/as-built-architecture.drawio) · [Editable network architecture](figures/as-built-network.drawio)

Use the assessment demo access code included in the JUNIA Learning report. The public GitHub documents do not contain the code. To test the live application, open AI Copilot and ask the following questions:

1. Show the top five products by gross revenue.
2. What is the return policy?
3. What are the top five products by gross revenue, and what is the return policy for these products?

The dashboard should display the previously ingested AdventureWorks sample. The `/health` endpoint provides liveness, `/ready` checks database connectivity, and `/api/config` exposes nonsecret configuration. The first request may take longer if the application or database needs to resume from idle. Do not initialize or recreate the current environment during assessment.

### Deployment from scratch

The detailed commands are in the [infrastructure README](../README.md) and [application README](https://github.com/junia-cloud-intelligence/enterprise-ai-app). Follow this sequence only for a new authorized deployment:

1. Sign in to Azure CLI, select the authorized subscription, register required providers and bootstrap the private remote state account. Use a unique resource suffix and align the SQL workload grant names with it.
2. Set the production variables and run `terraform init`, `terraform fmt -check -recursive` and `terraform validate`. Review the dependency-ordered foundation plan and provision the network, registry, storage, SQL database, identities, Key Vault and their required permissions before creating workloads.
3. Build the two Linux container images from the reviewed application commit and push them to the new ACR. Use the actual immutable release tag, not a historical tag for different content. Set `TF_VAR_release_image_tag` and disable the optional App Service frontend with `TF_VAR_enable_app_service=false`.
4. Populate runtime secrets through an authorized Key Vault operation; do not place their values in Git or Terraform. Initialize `database/azure.sql`, execute `database/workload-grants.sql`, generate the sales CSV and upload it with the three policy PDFs to the raw Blob container. Confirm managed identity permissions have propagated.
5. Review and apply the complete Terraform plan. Obtain `terraform output public_app_url`, start the ETL job and confirm execution success. Verify the dashboard, all three RAG paths, unauthorized HTTP 401, monitoring and enabled alert rules. Use actual resource names for the new environment.

A full empty-subscription redeployment has not been independently rehearsed. The existing system was deployed and verified incrementally.

### Operations and teardown

For future reviewed releases, build and push the new images, set the new release tag and review the Terraform plan before applying. Do not run concurrent applies against shared state. Retain the live environment through assessment. Only after assessment and team approval, with the same production variables, review and execute a destroy plan:

```cmd
terraform plan -destroy -var-file=environments/prod.tfvars -out=destroy.tfplan
terraform apply destroy.tfplan
```

Verify the actual resource inventory and billing before removing remote state storage. Key Vault purge protection may prevent immediate name reuse. Revoke external model credentials separately. Never delete the state account to initiate teardown.

### Project team

Fahad Farrukh developed and integrated the application, AI workflows and data pipeline, established the shared Terraform foundation and Azure resources, built and published container images, and coordinated deployment and final system validation. Ali Alaffi contributed policy and tagging, optional budget configuration, workload managed identities, Key Vault and RBAC, SQL grants, architecture documentation and the initial delivery report. Carol Jeffri J Antony Jayaraj contributed application telemetry and regression testing, Azure monitoring and storage diagnostics, alert rules, the monitoring dashboard and network documentation. Esther Opokua Gyakari is also a member of the registered project team. This report is submitted on behalf of all four members of Group 3.
