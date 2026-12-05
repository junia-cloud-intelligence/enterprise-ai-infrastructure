output "app_storage_account_name" {
  value = azurerm_storage_account.app.name
}

output "app_blob_url" {
  value = azurerm_storage_account.app.primary_blob_endpoint
}

output "raw_container_name" {
  value = azurerm_storage_container.data["raw"].name
}

output "sql_server_fqdn" {
  value = azurerm_mssql_server.main.fully_qualified_domain_name
}

output "sql_database_name" {
  value = azapi_resource.free_database.name
}

output "acr_name" {
  value = azurerm_container_registry.main.name
}

output "acr_login_server" {
  value = azurerm_container_registry.main.login_server
}
