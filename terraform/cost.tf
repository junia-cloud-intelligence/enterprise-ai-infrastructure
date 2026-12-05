variable "project_budget" {
  description = "Approved monthly project budget. Leave null until the operator confirms the scope, amount, dates, and recipients. Supply privately."
  type = object({
    amount     = number
    start_date = string
    end_date   = string
    emails     = set(string)
  })
  default   = null
  sensitive = true

  validation {
    condition = var.project_budget == null ? true : (
      var.project_budget.amount > 0 &&
      length(var.project_budget.emails) > 0
    )
    error_message = "A configured budget requires a positive amount and at least one recipient."
  }
}

resource "azurerm_consumption_budget_resource_group" "project" {
  count = nonsensitive(var.project_budget != null) ? 1 : 0

  name              = "enterprise-ai-monthly-budget"
  resource_group_id = azurerm_resource_group.prod.id
  amount            = var.project_budget.amount
  time_grain        = "Monthly"

  time_period {
    start_date = var.project_budget.start_date
    end_date   = var.project_budget.end_date
  }

  dynamic "notification" {
    for_each = toset([50, 80, 100])
    content {
      enabled        = true
      threshold      = notification.value
      operator       = "GreaterThan"
      threshold_type = "Actual"
      contact_emails = sort(tolist(var.project_budget.emails))
    }
  }
}

