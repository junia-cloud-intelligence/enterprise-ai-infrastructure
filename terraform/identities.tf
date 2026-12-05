resource "azurerm_user_assigned_identity" "workload" {
  for_each = toset(["backend", "frontend", "worker"])

  name                = "id-enterprise-ai-${each.key}-${var.name_suffix}"
  resource_group_name = azurerm_resource_group.prod.name
  location            = azurerm_resource_group.prod.location
  tags                = var.tags
}

output "workload_identity_ids" {
  description = "Resource IDs the deployment owner uses to attach workload identities to compute."
  value       = { for key, identity in azurerm_user_assigned_identity.workload : key => identity.id }
}

output "workload_client_ids" {
  description = "Client IDs the workloads use to select a user-assigned managed identity."
  value       = { for key, identity in azurerm_user_assigned_identity.workload : key => identity.client_id }
}

output "workload_principal_ids" {
  description = "Entra principal IDs used for workload role assignments."
  value       = { for key, identity in azurerm_user_assigned_identity.workload : key => identity.principal_id }
}
