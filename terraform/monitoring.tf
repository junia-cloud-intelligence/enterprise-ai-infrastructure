
resource "azurerm_log_analytics_workspace" "main" {
  name                = "law-enterprise-ai-${var.name_suffix}"
  location            = azurerm_resource_group.prod.location
  resource_group_name = azurerm_resource_group.prod.name

  sku               = "PerGB2018"
  retention_in_days = 30
  daily_quota_gb    = 0.5

  tags = var.tags
}

resource "azurerm_application_insights" "main" {
  name                = "appi-enterprise-ai-${var.name_suffix}"
  location            = azurerm_resource_group.prod.location
  resource_group_name = azurerm_resource_group.prod.name

  application_type = "web"
  workspace_id     = azurerm_log_analytics_workspace.main.id

  tags = var.tags
}

output "log_analytics_workspace_id" {
  description = "Resource ID of the monitoring workspace."
  value       = azurerm_log_analytics_workspace.main.id
}

output "application_insights_id" {
  description = "Resource ID of Application Insights."
  value       = azurerm_application_insights.main.id
}

resource "azurerm_monitor_action_group" "team_alerts" {
  name                = "ag-enterprise-ai-team"
  resource_group_name = azurerm_resource_group.prod.name
  short_name          = "AIAlerts"
  location            = "global"
  tags                = var.tags

  email_receiver {
    name                    = "Fahad"
    email_address           = "fahad.farrukh@student.junia.com"
    use_common_alert_schema = true
  }

  email_receiver {
    name                    = "Ali"
    email_address           = "ali.alaffi@student.junia.com"
    use_common_alert_schema = true
  }

  email_receiver {
    name                    = "Carol"
    email_address           = "carol-jeffri.j-antony-jayaraj@student.junia.com"
    use_common_alert_schema = true
  }
}

output "monitor_action_group_id" {
  description = "Resource ID of the team monitoring action group."
  value       = azurerm_monitor_action_group.team_alerts.id
}
