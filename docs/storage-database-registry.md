# Storage, database and registry — deployment batch 2

Status: proposed configuration until Terraform apply and service checks succeed.

## Design

- Application storage is distinct from the existing Terraform-state account. Standard LRS and Hot minimize cost for this small educational dataset; LRS does not protect against a region-wide outage.
- Private raw, processed and temporary containers. The existing worker reads the raw container (flat CSV/PDF names). The processed and temporary containers are available for future intermediate outputs; do not claim they are populated until verified.
- Lifecycle management transitions only raw/archive/ to Cool after 30 days, deletes temporary files after 7 days, and expires old versions/snapshots after 14 days. Soft delete retains deleted blobs and containers for 7 days. These are configured policies, not evidence that a lifecycle action has already occurred.
- Storage and SQL allow the application subnet via service endpoints plus the operator's current public IPv4 address for initialization. Shared keys and anonymous blob access are disabled. Service endpoints do not create private IPs. The data subnet remains reserved for future private endpoints; none are deployed in this cost-minimized batch.
- SQL uses Entra-only authentication, TLS 1.2, Proxy connection policy and an explicitly free-limit General Purpose Serverless database with AutoPause on free-limit exhaustion. Local backup redundancy reduces cost. Do not retry with paid overage if the free offer is unavailable.
- ACR Basic uses Entra authentication; admin credentials are disabled. ACR incurs a recurring charge unless a valid free allowance applies. Operator permissions are scoped to ACR and application storage. Separate workload identities and database grants will be added with compute/security.
- No OpenAI key is stored here. Key Vault and managed-identity runtime secret retrieval will be added later.

## Operator inputs and validation

From the infrastructure repository's terraform directory, with Azure CLI signed in and the original backend intact, set ARM_SUBSCRIPTION_ID and TF_VAR_operator_object_id / TF_VAR_operator_login / TF_VAR_operator_public_ip in the local shell. Never commit personal input values or plan/state files. For future deployment, retain the same operator values or intentionally transfer ownership.

Run terraform init, terraform fmt -recursive, terraform validate, then terraform plan -var-file=environments/prod.tfvars -out=batch2.tfplan. Review for unexpected changes/deletions and verify both free-limit flags. Apply only after approving estimated charges. If apply fails, inspect the remote state before retrying; Terraform can have created a subset of resources.

Verify storage/network rules, lifecycle, SQL free-limit flags and ACR settings after deployment. Terraform plan does not calculate pricing or prove free-offer eligibility. See https://learn.microsoft.com/en-us/azure/azure-sql/database/free-tier and https://azure.microsoft.com/en-us/pricing/details/container-registry/.
