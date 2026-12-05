data "azurerm_client_config" "vault_context" {}

resource "azurerm_key_vault" "main" {
  name                          = "kv-junia-ai-${var.name_suffix}"
  location                      = azurerm_resource_group.prod.location
  resource_group_name           = azurerm_resource_group.prod.name
  tenant_id                     = data.azurerm_client_config.vault_context.tenant_id
  sku_name                      = "standard"
  rbac_authorization_enabled    = true
  soft_delete_retention_days    = 7
  purge_protection_enabled      = true
  public_network_access_enabled = true
  tags                          = var.tags

  network_acls {
    bypass                     = "None"
    default_action             = "Deny"
    ip_rules                   = var.operator_public_ip == "" ? [] : [var.operator_public_ip]
    virtual_network_subnet_ids = [azurerm_subnet.app.id]
  }
}

output "key_vault_uri" {
  description = "Vault URL for backend and worker runtime configuration. This is not a secret."
  value       = azurerm_key_vault.main.vault_uri
}
