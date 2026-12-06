locals {
  monitoring_dashboard_metrics = [
    "requests/count",
    "requests/failed",
    "requests/duration"
  ]
}

resource "azurerm_portal_dashboard" "operations" {
  name                = "enterprise-ai-operations"
  resource_group_name = azurerm_resource_group.prod.name
  location            = azurerm_resource_group.prod.location

  tags = merge(var.tags, {
    "hidden-title" = "Enterprise AI Operations"
  })

  dashboard_properties = jsonencode({
    lenses = {
      "0" = {
        order = 0
        parts = {
          for i, metric in local.monitoring_dashboard_metrics : tostring(i) => {
            position = {
              x       = 0
              y       = i * 3
              colSpan = 8
              rowSpan = 3
            }
            metadata = {
              type = "Extension/Microsoft_Azure_Monitoring/PartType/MetricsChartPart"
              inputs = [{
                name = "queryInputs"
                value = {
                  timespan  = { duration = "PT1H" }
                  id        = azurerm_application_insights.main.id
                  chartType = 0
                  metrics = [{
                    name       = metric
                    resourceId = azurerm_application_insights.main.id
                  }]
                }
              }]
            }
          }
        }
      }
    }
    metadata = {
      model = {}
    }
  })
}
