variable "deploy_frontend_custom_image" {
  description = "Grant the frontend identity registry pull access only if the owner chooses a custom frontend image."
  type        = bool
  default     = false
}

locals {
  registry_pull_workloads = var.deploy_frontend_custom_image ? toset(["backend", "frontend", "worker"]) : toset(["backend", "worker"])
}

resource "azurerm_role_assignment" "workload_acr_pull" {
  for_each = local.registry_pull_workloads

  scope                = azurerm_container_registry.main.id
  role_definition_name = "AcrPull"
  principal_id         = azurerm_user_assigned_identity.workload[each.key].principal_id
  principal_type       = "ServicePrincipal"
}

resource "azurerm_role_assignment" "worker_raw_read" {
  scope                = azurerm_storage_container.data["raw"].id
  role_definition_name = "Storage Blob Data Reader"
  principal_id         = azurerm_user_assigned_identity.workload["worker"].principal_id
  principal_type       = "ServicePrincipal"
}

resource "azurerm_role_assignment" "llm_secret_read" {
  for_each = toset(["backend", "worker"])

  scope                = azurerm_key_vault.main.id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = azurerm_user_assigned_identity.workload[each.key].principal_id
  principal_type       = "ServicePrincipal"
}

# The deployment operator provisions secrets outside Terraform state.
resource "azurerm_role_assignment" "operator_vault_secrets" {
  scope                = azurerm_key_vault.main.id
  role_definition_name = "Key Vault Secrets Officer"
  principal_id         = var.operator_object_id
  principal_type       = "User"
}
