resource "azurerm_resource_group" "prod" {
  name     = "rg-enterprise-ai-prod"
  location = var.location
  tags     = var.tags
}
