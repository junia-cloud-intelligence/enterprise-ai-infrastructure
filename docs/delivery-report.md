# Enterprise Intelligence Hub — cloud delivery report

**JUNIA ISEN | Cloud Computing final project | December 2026**  
Team: Fahad Farrukh, Ali Alaffi, Carol Jeffri J Antony Jayaraj  
Deployment evidence: 6 December 2026.

**Public application:** [https://ca-ai-299637307.kindcliff-0cf35d3f.francecentral.azurecontainerapps.io](https://ca-ai-299637307.kindcliff-0cf35d3f.francecentral.azurecontainerapps.io)  
The assessment access code is provided privately by the project team, never in the repository or report. The live application and both compute workloads were tested successfully. App Service was planned but could not be provisioned because the student subscription had zero F1 quota; the web UI is served directly by the Container App. The final Terraform configuration makes App Service opt-in. The final convergence plan and live Azure Monitor chart rendering remain to be verified before submission.

## 1. Context and objectives

The project gives a retail team a single interface for sales analytics and policy questions. The dashboard reads an AdventureWorks historical sample; a LangGraph Copilot routes questions to SQL, document retrieval or both. A separate batch worker ingests CSV and PDF inputs. The objective is a reproducible, secured and low-cost Azure deployment, using two code repositories, infrastructure as code, managed identities, automated tests and observability. The policy documents are synthetic and the sales sample is historical, not confidential company data.

## 2. Architecture overview

![Deployed architecture](figures/as-built-architecture.svg)

[Editable architecture diagram](figures/as-built-architecture.drawio). The browser reaches managed HTTPS ingress on the FastAPI Container App. The same image serves the dashboard and chatbot static assets. SQL RAG generates guarded read-only queries; document RAG uses native SQL vector retrieval; hybrid RAG combines both. OpenAI provides generation and embeddings via runtime Key Vault retrieval. A separately built, manually triggered Container Apps Job reads raw Blob inputs and writes the database. ACR stores both images. Azure Monitor receives application and platform telemetry. App Service is an optional dedicated frontend, not part of the deployed path.

## 3. Storage design

| Store | Configuration and rationale |
|---|---|
| Blob object storage | Standard StorageV2, Hot, LRS; private raw, processed and temporary containers. The worker reads raw only; other containers are reserved. |
| Lifecycle | Archive files under raw/archive/ move to Cool after 30 days; temporary objects expire after 7 days; old versions/snapshots after 14 days. Seven-day blob/container soft delete and versioning support recovery. Actual timed transitions were not observed. |
| Azure SQL | General Purpose serverless Gen5, 0.5–2 vCores, 32 GB maximum, local backup redundancy; free offer with pause on exhaustion configured. Stores sales, analytics view, document chunks with VECTOR(1536) and ingestion history. |
| State storage | Separate private LRS blob container with Entra access, lease-based locking, versioning and seven-day soft delete. Bootstrap is documented and excluded from normal workload teardown. |

LRS limits cost for reproducible coursework data, but cannot provide regional disaster recovery. SQL provides relational and vector data in one service, avoiding a separate vector database. Public endpoints are restricted by service-level rules, not anonymous access. The initial operator IP exception remains for administration; remove it only with an authorized alternative access path.

## 4. Compute design

| Deployed workload | Configuration |
|---|---|
| Container App ca-ai-299637307 | Consumption; 0.5 vCPU / 1 GiB; 0–1 replicas; single revision; HTTPS ingress, target port 8000. Hosts web UI and API. |
| Job job-ai-299637307 | Consumption; 0.5 vCPU / 1 GiB; manual trigger; one completion and one parallel replica; 600-second timeout and one retry. No public ingress. |
| Optional App Service | Linux F1, Node.js frontend proxy; disabled in the default deployment due to quota. |

The web component responds to interactive requests and scales to zero when idle; the separate ETL component runs bounded batches and terminates. This implements two compute components with distinct roles. Both use managed identity image pulls from ACR. App Service would allow independent frontend releases, but quota requests in France Central and Germany West Central were unsuccessful. A VM would impose OS maintenance; AKS would add unnecessary cluster overhead; simple container instances lack the same integrated HTTP scaling and revision workflow. Cold starts are accepted for low usage.

![F1 quota request unsuccessful](figures/quota-france-central.png)

![Alternative region quota request unsuccessful](figures/quota-germany-west-central.png)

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

## 6. Cloud-native engineering

- Separate [application repository](https://github.com/junia-cloud-intelligence/enterprise-ai-app) and [infrastructure repository](https://github.com/junia-cloud-intelligence/enterprise-ai-infrastructure). Protected main branches require review and CI; the application had an administrator bypass option in the observed settings, not used for the shown application merge. Confirm final enforcement settings before delivery.
- Application CI runs pytest and Docker builds; local tests passed 52/52 after merge. Infrastructure CI runs Terraform format/validation without using shared state. Manual coordinator-led release; CD is optional in the brief and was not implemented.
- Terraform organizes domains in separate files, uses prod variables and a remote state backend with locking. Provider lock versions observed: AzureRM 4.81.0, AzAPI 2.14.0. Plans/state and secrets are excluded from Git. The state listed 43 managed resources (plus one data source) after the partial compute apply.
- Twelve-factor practices: tracked source and dependency manifests, runtime environment configuration, managed backing services, immutable release tags, separation of build/release/run, stateless HTTP processes, port binding, bounded worker, stdout/platform telemetry, local/cloud configuration parity and one-off administration. Limitations include a single-process request limiter, cold starts and manual release.
- Release image tag `581f5e8` (reviewed application PR #1, merge commit `ff690fa`). ACR repositories: enterprise-ai-backend and enterprise-ai-worker. Both images pushed successfully; no model keys embedded in images. The final documentation-only changes do not require new images.

![Application CI](figures/ci-application.png)

![Infrastructure CI](figures/ci-infrastructure.png)

![Reviewed application merge](figures/application-merged.png)

![Reviewed compute merge](figures/compute-merged.png)

## 7. Security, governance and monitoring

| Principal | Scope and permissions |
|---|---|
| Backend managed identity | ACR AcrPull; vault Secrets User; SQL SELECT on sales_analytics and document_chunks only. |
| Worker managed identity | ACR AcrPull; vault Secrets User; Blob Data Reader on raw; SQL SELECT/INSERT/DELETE on sales, document_chunks and ingestion_log. |
| Frontend identity | Provisioned for optional frontend, no direct data access. |
| Deployment operator | Scoped Blob Data Contributor, AcrPush, Key Vault Secrets Officer; Entra SQL administration. Subscription/project administrative privileges used for controlled deployment. |
| Teammates | Reader on the project resource group, GitHub collaboration via review; no independent state apply. |

Vault has RBAC, network rules, soft delete and purge protection. Secrets `openai-api-key` and `demo-access-code` were created directly as runtime data, not Terraform values. Entra-only SQL, disabled storage shared-key access and disabled ACR admin credentials reduce static secret exposure. Application endpoints require access in Azure mode even if a token is missing; a live unauthenticated overview request returned HTTP 401. Secret values must remain private. Backend and worker currently have vault-wide Secrets User access; finer per-secret scope is a future improvement.

![Enabled secret names only](figures/key-vault-secrets.png)

Mandatory project tags are owner=cloud-team, project=enterprise-ai, environment=prod on applicable Terraform resources. The audit-only tag policy definition and resource-group assignment are deployed; full compliance of all Azure-generated child resources is not yet demonstrated. Optional budget alerts remain disabled.

Application Insights, Log Analytics (0.5 GB daily quota), Blob diagnostic export, email action group and Azure Portal dashboard enterprise-ai-operations were created successfully. The three enabled scheduled log query alerts run every five minutes:

| Alert | Threshold |
|---|---|
| API 5xx | Over 5% in 10 minutes, at least 20 requests |
| API exceptions | Above zero in 10 minutes |
| API latency | p95 above 2,000 ms in 15 minutes, at least 20 requests |

Query validation was deferred at creation. Native Application Insights charts show live telemetry and the shared dashboard was repaired using three native chart tiles; the exported configuration is included in Terraform. Alert notification delivery and live KQL results have not been independently verified. See [monitoring documentation](monitoring.md), [dashboard queries](monitoring-dashboard-queries.md) and [observability handover](observability-implementation.md).

**Live Azure monitoring evidence (6 December 2026):** the six-hour Application Insights overview recorded 22 server requests, 6 failed requests and average response time of 1.16 seconds. The failure count is not equivalent to a 5xx count; status-code breakdown and alert delivery were not verified. The native metrics were pinned to the existing shared dashboard and the old broken tiles removed. The portal export contains all three native tiles. Terraform now uses the exported properties with parameterized Application Insights identifiers and map-form lenses/parts. A final apply and chart-rendering check are required to confirm IaC synchronization.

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
| Final compute configuration | Apply completed: 0 added, 1 diagnostic setting changed, 0 destroyed; public URL resolves to Container Apps |
| App Service | Not provisioned; F1 quota 0, requests unsuccessful |

![Live Azure SQL dashboard](figures/live-business-dashboard.png)

![Live SQL RAG](figures/live-sql-rag.png)

![Live document RAG](figures/live-document-rag.png)

A successful ETL execution on already-ingested inputs demonstrates cloud execution, not a new full ingestion from empty storage. Further work includes an empty-environment redeployment rehearsal, alert notification test, tighter egress, per-secret RBAC, retries for SQL serverless cold starts, better hybrid answer rendering and distributed rate limiting. The deployment initially required registration of resource providers and correction of the portal dashboard JSON schema and replacement of broken chart tiles with native Azure charts. The team recovered a partially created policy via Terraform import rather than deleting it. No paid App Service fallback was used.

## 10. Annexes and handover

- [Application](https://github.com/junia-cloud-intelligence/enterprise-ai-app) and [infrastructure](https://github.com/junia-cloud-intelligence/enterprise-ai-infrastructure). Public URL above; provide the access code privately to the assessor. Verify professor repository access and successful latest CI runs before submitting.
- [Recreate and destroy instructions](../README.md), [bootstrap](bootstrap.md), [storage/database/registry](storage-database-registry.md), [monitoring](monitoring.md), [network](network.md), [original team PR #4](https://github.com/junia-cloud-intelligence/enterprise-ai-infrastructure/pull/4).
- Fahad: application, shared IaC foundation, images, deployment and integration. Ali: policy, optional budget, workload identity/RBAC, SQL grants and initial delivery report. Carol: telemetry, QA regression, Azure monitoring/alerts/dashboard and network documentation. Team contributions integrated through reviewed PRs.
- Retain the live environment through assessment. Only the authorized operator should review/apply a destroy plan afterwards; keep remote state until cleanup is verified. Revoke external model credentials separately.
