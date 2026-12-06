resource "azurerm_monitor_scheduled_query_rules_alert_v2" "api_5xx" {
  name                = "alert-enterprise-ai-api-5xx"
  resource_group_name = azurerm_resource_group.prod.name
  location            = azurerm_resource_group.prod.location

  display_name = "Enterprise AI - API 5xx Error Rate"
  description  = "Triggers when API 5xx errors exceed 5 percent with at least 20 requests."
  enabled      = true
  severity     = 2

  evaluation_frequency = "PT5M"
  window_duration      = "PT10M"
  scopes               = [azurerm_log_analytics_workspace.main.id]

  criteria {
    query = <<-QUERY
      AppRequests
      | where TimeGenerated >= ago(10m)
      | summarize TotalRequests=count(),
                  FailedRequests=countif(toint(ResultCode) >= 500)
      | where TotalRequests >= 20
      | extend FailurePercentage =
          100.0 * todouble(FailedRequests) / todouble(TotalRequests)
      | project TimeGenerated=now(), FailurePercentage
    QUERY

    time_aggregation_method = "Maximum"
    metric_measure_column   = "FailurePercentage"
    operator                = "GreaterThan"
    threshold               = 5

    failing_periods {
      minimum_failing_periods_to_trigger_alert = 1
      number_of_evaluation_periods             = 1
    }
  }

  action {
    action_groups = [azurerm_monitor_action_group.team_alerts.id]
  }

  auto_mitigation_enabled = true
  skip_query_validation   = true
  tags                    = var.tags
}

resource "azurerm_monitor_scheduled_query_rules_alert_v2" "api_latency" {
  name                = "alert-enterprise-ai-api-latency"
  resource_group_name = azurerm_resource_group.prod.name
  location            = azurerm_resource_group.prod.location

  display_name = "Enterprise AI - API Response Latency"
  description  = "Triggers when p95 API latency exceeds 2 seconds with at least 20 requests."
  enabled      = true
  severity     = 2

  evaluation_frequency = "PT5M"
  window_duration      = "PT15M"
  scopes               = [azurerm_log_analytics_workspace.main.id]

  criteria {
    query = <<-QUERY
      AppRequests
      | where TimeGenerated >= ago(15m)
      | summarize TotalRequests=count(),
                  P95LatencyMs=percentile(DurationMs, 95)
      | where TotalRequests >= 20
      | project TimeGenerated=now(), P95LatencyMs
    QUERY

    time_aggregation_method = "Maximum"
    metric_measure_column   = "P95LatencyMs"
    operator                = "GreaterThan"
    threshold               = 2000

    failing_periods {
      minimum_failing_periods_to_trigger_alert = 1
      number_of_evaluation_periods             = 1
    }
  }

  action {
    action_groups = [azurerm_monitor_action_group.team_alerts.id]
  }

  auto_mitigation_enabled = true
  skip_query_validation   = true
  tags                    = var.tags
}


resource "azurerm_monitor_scheduled_query_rules_alert_v2" "api_exceptions" {
  name                = "alert-enterprise-ai-api-exceptions"
  resource_group_name = azurerm_resource_group.prod.name
  location            = azurerm_resource_group.prod.location

  display_name = "Enterprise AI - Application Exceptions"
  description  = "Triggers when application exceptions are recorded."
  enabled      = true
  severity     = 2

  evaluation_frequency = "PT5M"
  window_duration      = "PT10M"
  scopes               = [azurerm_log_analytics_workspace.main.id]

  criteria {
    query = <<-QUERY
      AppExceptions
      | where TimeGenerated >= ago(10m)
      | summarize ExceptionCount=count()
      | project TimeGenerated=now(), ExceptionCount
    QUERY

    time_aggregation_method = "Maximum"
    metric_measure_column   = "ExceptionCount"
    operator                = "GreaterThan"
    threshold               = 0

    failing_periods {
      minimum_failing_periods_to_trigger_alert = 1
      number_of_evaluation_periods             = 1
    }
  }

  action {
    action_groups = [azurerm_monitor_action_group.team_alerts.id]
  }

  auto_mitigation_enabled = true
  skip_query_validation   = true
  tags                    = var.tags
}
