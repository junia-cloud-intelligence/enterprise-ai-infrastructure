provider "azapi" {}

resource "azurerm_mssql_server" "main" {
  name                          = "sql-junia-ai-${var.name_suffix}"
  resource_group_name           = azurerm_resource_group.prod.name
  location                      = azurerm_resource_group.prod.location
  version                       = "12.0"
  minimum_tls_version           = "1.2"
  connection_policy             = "Proxy"
  public_network_access_enabled = true
  tags                          = var.tags

  azuread_administrator {
    login_username              = var.operator_login
    object_id                   = var.operator_object_id
    azuread_authentication_only = true
  }
}

# Microsoft documents using AzAPI to configure the free offer on creation.
# Never remove the free-limit properties to work around an eligibility error.
resource "azapi_resource" "free_database" {
  type      = "Microsoft.Sql/servers/databases@2023-08-01"
  name      = "enterprise_ai"
  parent_id = azurerm_mssql_server.main.id
  location  = azurerm_resource_group.prod.location
  tags      = var.tags

  body = {
    sku = {
      name     = "GP_S_Gen5"
      tier     = "GeneralPurpose"
      family   = "Gen5"
      capacity = 2
    }
    properties = {
      createMode                       = "Default"
      maxSizeBytes                     = 34359738368
      requestedBackupStorageRedundancy = "Local"
      useFreeLimit                     = true
      freeLimitExhaustionBehavior      = "AutoPause"
      autoPauseDelay                   = 60
      minCapacity                      = 0.5
    }
  }
}

resource "azurerm_mssql_virtual_network_rule" "app" {
  name      = "allow-app-subnet"
  server_id = azurerm_mssql_server.main.id
  subnet_id = azurerm_subnet.app.id
}

# Explicit operator IP for initial schema creation, not the broad Azure-services rule.
resource "azurerm_mssql_firewall_rule" "operator" {
  count            = var.operator_public_ip == "" ? 0 : 1
  name             = "allow-initialization-client"
  server_id        = azurerm_mssql_server.main.id
  start_ip_address = var.operator_public_ip
  end_ip_address   = var.operator_public_ip
}
