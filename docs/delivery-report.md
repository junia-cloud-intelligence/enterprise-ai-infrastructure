# Enterprise Intelligence Hub | Cloud delivery report

**JUNIA · Cloud Computing final project**  
**Evidence snapshot: 5 December 2026 · Submission deadline: 7 December 2026**

## 1. Context and objectives

Enterprise Intelligence Hub gives a retail team one place to explore sales and ask questions about business documents. The dashboard reads structured sales data; the Copilot can route questions to SQL, document retrieval, or both. A separate extract, transform and load (ETL) worker ingests CSV and PDF inputs. The objective was to demonstrate a repeatable, secure and cost-conscious Azure design, with separate application and infrastructure repositories.

**Delivery status.** The Azure network, Blob Storage account, SQL server and database, and container registry were observed in the production resource group. Both GitHub CI workflows passed. Two Linux Docker images were built and tested locally with synthetic fixtures. Public hosting, managed-identity integration, the tag-policy assignment, the optional budget and the production monitoring dashboard are not confirmed deployed. A teammate reports a separate Azure SQL and OpenAI integration test in [app PR #1](https://github.com/junia-cloud-intelligence/enterprise-ai-app/pull/1); that is not evidence that the final public deployment or the managed-identity path is ready.

## 2. Architecture overview

![Azure architecture: current foundation and proposed runtime](figures/architecture.svg)

The target frontend is an Azure App Service site that serves the dashboard and chat UI. The FastAPI backend in Azure Container Apps handles requests, reads SQL, retrieves relevant document chunks and, in live model mode, calls the configured model provider. The optional Container Apps Job has no public ingress. It reads raw files from Blob Storage and writes sales, document chunks and ingestion metadata to Azure SQL. Azure Container Registry (ACR) holds release images under the deployment design. Successful local image builds do not prove that these images have been pushed to ACR.

Azure SQL stores structured sales and document vectors together, avoiding a separate database for this dataset. Blob Storage keeps large source files out of the database. Serving the frontend from FastAPI, as in the local demo, would simplify routing and deployment; separating the frontend and API gives them different compute roles and independent release lifecycles, at the cost of another service and integration step.

## 3. Storage design

| Store | Configuration and rationale |
|---|---|
| Application object storage | Standard StorageV2, Hot by default, locally redundant storage (LRS). Private `raw`, `processed` and `temporary` containers are defined in Terraform. The worker currently uses `raw`; the other containers are reserved. Hot suits frequently read input. LRS is an economical choice for reproducible coursework data but does not protect against a regional outage. |
| Lifecycle and recovery | Archive blobs under `raw/archive/` move to Cool after 30 days without modification; objects in `temporary/` expire after 7 days; old versions and snapshots expire after 14 days. Blob and container soft delete retain deleted material for 7 days. Rules are defined in code; actual transitions were not observed. |
| Relational and vector storage | Azure SQL Database `enterprise_ai`, General Purpose serverless Gen5, 0.5 minimum and 2 maximum vCores, 32 GiB maximum and local backup redundancy in code. The free offer is requested with auto-pause on allowance exhaustion; verify eligibility and the settings before release. SQL stores the analytics view, document chunks and vectors, and ingestion metadata. |
| Terraform state | Separate Standard LRS storage account and private `tfstate` container. Azure CLI/Entra authentication and blob lease locking protect the shared state; versioning and seven-day soft delete support recovery. This account is bootstrapped separately and retained through workload cleanup. |

## 4. Compute design

| Role | Target and scaling approach |
|---|---|
| Frontend | Azure App Service. Start with one instance on an eligible tier; verify support for the chosen runtime or custom container before choosing the SKU. Scale up or out if justified and supported by that tier. The frontend does not need SQL access. |
| Backend API | Container Apps Consumption with a Linux FastAPI image. Start with low replica limits and allow scale-to-zero for infrequent demo use if cold starts are acceptable. Keep one minimum replica during assessment only if latency requires it and the budget permits. Use `/health` for liveness and `/ready` for database readiness. |
| Optional ingestion | Container Apps Job running the separate worker image on demand or on a schedule. Run one job at a time; it exits after the batch. Do not schedule simultaneous ingestions. |

Container Apps supplies managed ingress, HTTP scaling and container revisions without a cluster. A single App Service could host a small combined web app but would couple web delivery to the API release. A VM would require OS patching and manual scaling; AKS would add cluster overhead; simple container instances would not provide the same managed HTTP and revision workflow. The frontend and backend split is the target design, not proof of two live Azure compute services.

## 5. Network design

![Production network and proposed traffic flows](figures/network.svg)

France Central hosts `vnet-enterprise-ai` (`10.0.0.0/16`). `snet-app` (`10.0.1.0/24`) is delegated to Container Apps and has Storage, SQL and Key Vault service endpoints. `snet-data` (`10.0.2.0/24`) is reserved for future private endpoints; none were observed.

| NSG | Priority and direction | Rule |
|---|---|---|
| `nsg-app` | 100 in; 110 in; 4000 in | Allow intra-app-subnet traffic; allow Azure Load Balancer TCP probes on 30000–32767; deny other inbound. |
| `nsg-app` | 100 out; 110 out; 120 out | Allow intra-app-subnet traffic; allow Azure DNS at `168.63.129.16:53`; allow TCP 443 outbound for registry, Azure dependencies and the model provider. |
| `nsg-app` | 130 out; 140 out; 4000 out | Allow TCP 1433 to the SQL service tag and to the reserved data subnet; deny other outbound. |
| `nsg-data` | 100 in; 4000 in | Permit TCP 443 and 1433 from the app subnet; deny other inbound. |

Target flow: browser → public HTTPS frontend → authenticated API → SQL over TCP 1433. The worker uses HTTPS to Blob Storage and SQL over TCP 1433. App/worker reach the vault and model services over HTTPS as needed. Plan to constrain allowed frontend origins if the browser calls the API directly; CORS does not replace authentication. Managed public Container Apps ingress is controlled separately from the workload subnet NSG. Service endpoints do not give PaaS services private IP addresses. SQL and Blob Storage use service-level network rules for the application subnet and, during initialization only, an explicitly approved operator IP. HTTPS egress is broad and is not an FQDN allowlist.

## 6. Cloud-native engineering

- **Branching.** Work lands through feature branches and pull requests with readable commit messages, CI and review. Screens of the main-targeted PRs showed that one approval was required. Capture the effective required checks and protection settings on both `main` branches before submission. The [SQL grants PR](https://github.com/junia-cloud-intelligence/enterprise-ai-app/pull/2) targets the Intelligence Hub feature branch so it shows only the dependent SQL change; after the upgrade lands, retarget if needed and recheck the diff.
- **Application CI.** Installs Python development dependencies, runs pytest and builds the backend and worker images. [Application CI #3, successful](https://github.com/junia-cloud-intelligence/enterprise-ai-app/actions/runs/47552282500).
- **Infrastructure CI.** Runs `terraform fmt -check -recursive`, `terraform init -backend=false` and `terraform validate`. [Terraform CI #4, successful](https://github.com/junia-cloud-intelligence/enterprise-ai-infrastructure/actions/runs/47550246731). These checks do not contact the shared backend, run an Azure plan or deploy. No automatic Azure deployment was verified; the release plan is coordinator-led.
- **IaC organization.** `terraform/` separates networking, storage, database and registry; proposed governance, budget, identity and vault changes are also separated by domain. `environments/prod.tfvars` holds nonsecret configuration. State is remote, and outputs expose identifiers such as the resource group, registry and SQL hostname. Add final frontend/API URLs as outputs once compute is defined.
- **Twelve-factor practices.** Tracked code and dependency manifests plus Dockerfiles make builds reproducible. Environment-specific settings are externalized. Azure SQL, Blob and the model API are attached services, while the local demo substitutes test dependencies. The web container binds a port; the separate worker is a one-off process. Logs should be emitted to the platform, and live persistence should stay in backing services rather than container filesystems.

| CI evidence required by brief | Source for capture |
|---|---|
| Application pipeline screenshot | [Successful test job](https://github.com/junia-cloud-intelligence/enterprise-ai-app/actions/runs/47552282500/job/145774467218), showing pytest and both image builds. |
| Infrastructure pipeline screenshot | [Successful validation job](https://github.com/junia-cloud-intelligence/enterprise-ai-infrastructure/actions/runs/47550246731/job/145768040688), showing format, initialization and validation. |

![Application CI passing tests and Docker builds](figures/ci-application.png)

![Terraform CI passing format and validation checks](figures/ci-infrastructure.png)

## 7. Security, governance and monitoring

### Identities and secrets

| Identity | Proposed access |
|---|---|
| Backend | ACR pull, Key Vault secret read, SQL `SELECT` only on `dbo.sales_analytics` and `dbo.document_chunks`. |
| Worker | ACR pull, Key Vault secret read, Blob Data Reader on `raw`, and SQL `SELECT`, `INSERT` and `DELETE` on `dbo.sales`, `dbo.document_chunks` and `dbo.ingestion_log`. This supports replacing rows during ingestion without general database write access. |
| Frontend | No direct SQL, Blob or vault access. ACR pull is opt-in if the frontend is deployed as a custom image. |

The [workload security PR](https://github.com/junia-cloud-intelligence/enterprise-ai-infrastructure/pull/3) defines separate user-assigned managed identities and an RBAC-enabled Key Vault with restricted networking. Attach the correct identities to the deployed workload and select them explicitly for registry/runtime access. The SQL administrator creates Entra-backed database users through the [SQL grants script PR](https://github.com/junia-cloud-intelligence/enterprise-ai-app/pull/2) after the schema and identities exist. The deployment operator inserts secret values separately; they do not belong in Terraform, plan files, the repository or image layers. SQL is Entra-only, Blob shared keys are disabled, and the registry admin user is disabled in Terraform.

Before enabling public access, make Azure API authentication default to closed and verify that an unauthenticated request is rejected. Configure the authorized frontend path and restrict origins as appropriate. Apply request limits before enabling a paid model. Do not embed an application access token in browser JavaScript.

### Governance

On 5 December, the production resource group and the seven top-level resources visible in the group had `owner=cloud-team`, `project=enterprise-ai` and `environment=prod`. This audit covered the observed inventory, not new resources or every child resource. [Infrastructure PR #1](https://github.com/junia-cloud-intelligence/enterprise-ai-infrastructure/pull/1) proposes an audit-only Azure Policy assignment for taggable resources missing any of the keys. The policy would report missing tags, not block deployments, populate tags or validate their values. [Infrastructure PR #2](https://github.com/junia-cloud-intelligence/enterprise-ai-infrastructure/pull/2) proposes opt-in actual-spend notifications at 50%, 80% and 100% of a monthly budget; these are thresholds on one budget, not three operational alerts, and they do not cap spend.

### Monitoring and alerts

The application can send telemetry when `APPLICATIONINSIGHTS_CONNECTION_STRING` is set. The target is Azure Monitor with workspace-based Application Insights and Log Analytics, backed by an Azure Workbook showing availability, requests, errors, latency and job outcomes. Below are **proposed** alert rules and starting thresholds, not verified Azure configuration:

| Rule | Starting threshold | Action |
|---|---|---|
| Public availability | At least two consecutive failed checks against the approved public endpoint | Notify project action group; inspect frontend and API readiness. |
| API HTTP 5xx | Over 5% for 10 minutes with at least 20 requests | Inspect exceptions, dependency failures and recent revisions. |
| API latency | p95 above 2 seconds over 15 minutes with at least 20 requests | Check cold starts, SQL and model dependency timings. |

Use an authorized synthetic check for paths that require authentication. Test the action group and show actual metric data before claiming alert coverage. **Dashboard evidence pending:** capture the real Azure Workbook or dashboard after telemetry is live and add it as `figures/azure-monitoring.png`. Record the time range and confirm three operational alerts are enabled. Do not substitute the app's business dashboard for the Azure monitoring dashboard.

## 8. Monthly cost estimate

France Central, 30 days, low-traffic demonstration. EUR list-rate assumptions are planning figures, not a quotation or actual spend. Excludes tax, student credits, Internet egress, alert meters and OpenAI fees unless stated.

| Item | Monthly assumption | Estimate |
|---|---|---:|
| ACR Basic | €0.1519/day × 30, no extra registry storage | €4.56 |
| Application Blob + state | 5 GB Hot LRS at €0.0175/GB-month; 10k writes and 10k reads | €0.15 |
| Azure SQL | Eligible free General Purpose serverless offer, pause rather than charge after free limit | €0.00 conditional |
| Backend and worker | 0.5 vCPU / 1 GiB, 20 combined active replica-hours and 10,000 backend requests; scale to zero | €0.00 if within shared Consumption free grants |
| Frontend App Service | Free tier if eligible and compatible; otherwise use the priced alternative below | €0.00 conditional |
| Key Vault Standard | 10,000 standard operations at €0.0273 per 10,000 | €0.03 |
| Log Analytics | 1 billable GB of Analytics Logs at €2.5158/GB, before any included allowance | €2.52 |
| **Low-traffic scenario subtotal** | **Excludes the unpriced items above** | **€7.26/month** |

A paid frontend increases the subtotal by its plan charge each month even when idle. For example, Linux App Service B1 at €0.016408/hour × 720 hours adds approximately €11.81, giving a subtotal of **€19.07/month**. Additional billed log ingestion at 5 GB rather than 1 GB adds approximately €10.06 before any included allowance. Confirm the final SKU, alert meters and forecast in [Azure Pricing Calculator](https://azure.microsoft.com/fr-fr/pricing/calculator/) and use [Azure Retail Prices API](https://learn.microsoft.com/en-us/rest/api/cost-management/retail-prices/azure-retail-prices), [Container Apps pricing](https://azure.microsoft.com/en-us/pricing/details/container-apps/) and the [Azure SQL free-offer terms](https://learn.microsoft.com/en-us/azure/azure-sql/database/free-tier) to reproduce the assumptions. Keep the optional budget disabled until amount, dates and recipients are approved.

**External model cost is separate.** Offline demo mode incurs no API fees. For 1,000 monthly Copilot interactions averaging 2,000 aggregate input and 500 aggregate output tokens across all calls per interaction, plus one million embedding tokens, estimate `2 × input rate + 0.5 × output rate + 1 × embedding rate` using [provider rates per million tokens](https://developers.openai.com/api/docs/pricing) for the actual deployed models. The Azure budget does not track a separate OpenAI account.

## 9. Limits, tests and lessons learned

- **Local smoke test, app commit `e47e2b9`:** both Linux images built; the worker ingested 120 synthetic sales rows and three PDFs and exited successfully. `/health`, `/ready`, `/api/overview`, `/api/documents` and a hybrid `/api/ask` request returned HTTP 200. Offline mode uses deterministic SQL and document retrieval; it does not prove a generated answer, production networking, managed-identity sign-in or live model billing.
- **Open work at snapshot:** merge reviewed changes, finish the Terraform runtime and monitoring configuration, verify image publication to ACR, apply the policy and any approved budget, and capture a working authenticated public URL with telemetry and screenshots. Do not report the project as fully deployed until that evidence exists.
- **Design trade-offs:** LRS and a reserved private-endpoint subnet reduced initial cost but are not regional disaster recovery or private isolation. Scale-to-zero can add cold starts. Small, separate PRs made review easier, but the live dependencies still need a single coordinated release. Next iteration: verify private-endpoint and DNS needs, add an authenticated integration test and introduce a reviewed, identity-based deployment workflow if the student subscription permits.

## 10. Annexes: repositories, deployment and teardown

### Repositories

- [Application](https://github.com/junia-cloud-intelligence/enterprise-ai-app): web/API, ingestion, Dockerfiles and SQL.
- [Infrastructure](https://github.com/junia-cloud-intelligence/enterprise-ai-infrastructure): Terraform, remote-state bootstrap and report. See [bootstrap notes](https://github.com/junia-cloud-intelligence/enterprise-ai-infrastructure/blob/main/docs/bootstrap.md) and [storage/database/registry notes](https://github.com/junia-cloud-intelligence/enterprise-ai-infrastructure/blob/main/docs/storage-database-registry.md).

### Recreate the environment (deployment coordinator and SQL administrator)

1. Select the authorized Azure subscription, confirm France Central SKUs and register the required resource providers. For a **new** environment only, run the documented Windows `bootstrap/bootstrap.cmd` from an authenticated Azure CLI session, create the private state container and update the backend to point at the new account. Do not rerun bootstrap for the existing shared environment.
2. Start from the reviewed commits. In the infrastructure root set `ARM_SUBSCRIPTION_ID` plus `TF_VAR_operator_object_id`, `TF_VAR_operator_login` and `TF_VAR_operator_public_ip` privately. Review the region, stable naming suffix, SQL free-limit flags and role-assignment permissions. Initialize and review a plan before any apply:
   
   ```bash
   terraform -chdir=terraform init
   terraform -chdir=terraform fmt -check -recursive
   terraform -chdir=terraform validate
   terraform -chdir=terraform plan -var-file=environments/prod.tfvars -out=release.tfplan
   # Only the authorized coordinator, after review:
   terraform -chdir=terraform apply release.tfplan
   ```
3. Build and push the reviewed backend and worker Linux amd64 images to ACR under immutable commit tags; publish a frontend image only if the approved frontend approach requires one. Use the approved runtime Terraform to deploy or update compute, networking and monitoring after verifying permissions and cost. The baseline alone does not recreate the full target.
4. Initialize `enterprise_ai` from the app repository's `database/azure.sql`. Verify the deployed identities and run `database/workload-grants.sql` as the Entra SQL administrator. Put sample source files in `raw` via an authorized operator rather than granting the read-only worker upload rights. Remove any temporary IP exceptions no longer needed.
5. Attach the identities, configure Azure mode and consistent SQL/Blob/model settings, populate the vault separately, and enforce application access before public exposure. Run ingestion once and verify authenticated frontend/API checks, SQL and document responses, denied unauthorized access, telemetry, enabled alerts and the public frontend URL.

### Teardown (authorized coordinator)

After assessment and team approval, disable public access and schedules. Export permitted evidence/data, review `terraform -chdir=terraform plan -destroy -var-file=environments/prod.tfvars -out=destroy.tfplan`, and apply that saved destroy plan only after checking the exact scope. Confirm no billable project resources remain, remove external credentials and alerts if applicable, and retain the separate state account until destruction and any retention requirements are confirmed. Never delete the state account to initiate teardown.

### Before submission

- [ ] Add actual GitHub Actions screenshots and the Azure monitoring screenshot at the named paths; embed them below the evidence entries.
- [ ] Confirm the professor can open both repositories and verify branch protections/checks; complete any outdated README deployment notes.
- [ ] Add the verified public URL, final SKUs, alert status and deployment evidence; update any open status above.
- [ ] Place this report and `figures/` in infrastructure `docs/` and submit via a normal reviewed PR.

