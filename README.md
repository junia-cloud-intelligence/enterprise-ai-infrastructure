# Enterprise Intelligence Hub — Azure infrastructure

Live demo: [https://ca-ai-299637307.kindcliff-0cf35d3f.francecentral.azurecontainerapps.io](https://ca-ai-299637307.kindcliff-0cf35d3f.francecentral.azurecontainerapps.io). Access code supplied privately. App Service is optional and disabled by default because Azure for Students did not allocate F1 quota. The deployed Container App serves both web and API; the independent Container Apps Job runs ETL. See [delivery report](docs/delivery-report.md), [architecture](docs/figures/as-built-architecture.drawio) and [network](docs/figures/as-built-network.drawio).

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

For a different name suffix, use the actual job name from Terraform output. Test the public UI using the private code, SQL, document and hybrid questions, and HTTP 401 without a code. Inspect the Azure Monitor dashboard, logs and three enabled alert rules. Save real screenshots, not secret values. See [monitoring queries](docs/monitoring-dashboard-queries.md) and [observability handover](docs/observability-implementation.md).

## Engineering and cost

Terraform files are separated by domain; remote state is locked in Azure Blob. All resource changes are reviewed through GitHub PRs; CI validates Terraform. CD is optional and not implemented. See the report for the estimated monthly cost and known limitations. Keep optional budget disabled unless approved. F1 quota requests were rejected, so no paid App Service plan was deployed. The monitoring quota is not a hard spend cap.

## Teardown

After assessment and explicit team approval, with the same variables (including release tag and App Service toggle), run `terraform plan -destroy -var-file=environments/prod.tfvars -out=destroy.tfplan`, inspect scope, then `terraform apply destroy.tfplan`. Verify actual billing/resource inventory, retain remote state until cleanup is confirmed, and revoke external credentials separately. Never delete the state account to initiate teardown. Key Vault purge protection may prevent immediate name reuse. Do not tear down the current demo before assessment.
