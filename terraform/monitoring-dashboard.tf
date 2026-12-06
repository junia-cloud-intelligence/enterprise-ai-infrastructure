# Native Azure Monitor charts exported from the working shared dashboard.
resource "azurerm_portal_dashboard" "operations" {
  name                = "enterprise-ai-operations"
  resource_group_name = azurerm_resource_group.prod.name
  location            = azurerm_resource_group.prod.location
  tags = merge(var.tags, {
    "hidden-title" = "Enterprise AI Operations"
  })

  dashboard_properties = templatefile("${path.module}/dashboard/operations.json.tftpl", {
    app_insights_id   = azurerm_application_insights.main.id
    app_insights_name = azurerm_application_insights.main.name
  })
}
