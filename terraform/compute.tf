variable "enable_app_service" {
  description = "Deploy the optional App Service frontend only when subscription quota permits."
  type        = bool
  default     = false
}

variable "release_image_tag" {
  description = "Immutable Git commit tag of both images already uploaded to ACR."
  type        = string
  validation {
    condition     = can(regex("^[a-f0-9]{7,40}$", var.release_image_tag))
    error_message = "Use the Git commit SHA (7 to 40 hexadecimal characters)."
  }
}

locals {
  backend_name  = "ca-ai-${var.name_suffix}"
  frontend_name = "web-ai-${var.name_suffix}"
  worker_name   = "job-ai-${var.name_suffix}"
  runtime_common = {
    APP_MODE                              = "azure"
    LLM_PROVIDER                          = "openai"
    OPENAI_MODEL                          = "gpt-4o-mini"
    OPENAI_EMBEDDING_MODEL                = "text-embedding-3-small"
    SQL_SERVER                            = azurerm_mssql_server.main.fully_qualified_domain_name
    SQL_DATABASE                          = azapi_resource.free_database.name
    KEY_VAULT_URL                         = azurerm_key_vault.main.vault_uri
    LLM_SECRET_NAME                       = "openai-api-key"
    APPLICATIONINSIGHTS_CONNECTION_STRING = azurerm_application_insights.main.connection_string
  }
}

resource "azurerm_container_app_environment" "main" {
  name                           = "cae-ai-${var.name_suffix}"
  location                       = azurerm_resource_group.prod.location
  resource_group_name            = azurerm_resource_group.prod.name
  infrastructure_subnet_id       = azurerm_subnet.app.id
  internal_load_balancer_enabled = false
  log_analytics_workspace_id     = azurerm_log_analytics_workspace.main.id
  workload_profile {
    name                  = "Consumption"
    workload_profile_type = "Consumption"
  }
  tags       = var.tags
  depends_on = [azurerm_subnet_network_security_group_association.app]
}

resource "azurerm_container_app" "backend" {
  name                         = local.backend_name
  resource_group_name          = azurerm_resource_group.prod.name
  container_app_environment_id = azurerm_container_app_environment.main.id
  revision_mode                = "Single"
  workload_profile_name        = "Consumption"
  tags                         = var.tags

  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.workload["backend"].id]
  }
  registry {
    server   = azurerm_container_registry.main.login_server
    identity = azurerm_user_assigned_identity.workload["backend"].id
  }
  ingress {
    external_enabled           = true
    allow_insecure_connections = false
    target_port                = 8000
    transport                  = "auto"
    traffic_weight {
      latest_revision = true
      percentage      = 100
    }
  }
  template {
    min_replicas = 0
    max_replicas = 1
    container {
      name   = "backend"
      image  = "${azurerm_container_registry.main.login_server}/enterprise-ai-backend:${var.release_image_tag}"
      cpu    = 0.5
      memory = "1Gi"
      dynamic "env" {
        # Connection string is telemetry ingestion configuration, not an OpenAI key.
        for_each = toset(["APP_MODE", "LLM_PROVIDER", "OPENAI_MODEL", "OPENAI_EMBEDDING_MODEL", "SQL_SERVER", "SQL_DATABASE", "KEY_VAULT_URL", "LLM_SECRET_NAME", "APPLICATIONINSIGHTS_CONNECTION_STRING"])
        content {
          name  = env.value
          value = local.runtime_common[env.value]
        }
      }
      env {
        name  = "AZURE_CLIENT_ID"
        value = azurerm_user_assigned_identity.workload["backend"].client_id
      }
      env {
        name  = "APP_ACCESS_SECRET_NAME"
        value = "demo-access-code"
      }
      env {
        name  = "REQUIRE_APP_ACCESS"
        value = "true"
      }
    }
  }
  depends_on = [azurerm_role_assignment.workload_acr_pull, azurerm_role_assignment.llm_secret_read]
}

resource "azurerm_container_app_job" "worker" {
  name                         = local.worker_name
  resource_group_name          = azurerm_resource_group.prod.name
  location                     = azurerm_resource_group.prod.location
  container_app_environment_id = azurerm_container_app_environment.main.id
  workload_profile_name        = "Consumption"
  replica_timeout_in_seconds   = 600
  replica_retry_limit          = 1
  tags                         = var.tags
  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.workload["worker"].id]
  }
  registry {
    server   = azurerm_container_registry.main.login_server
    identity = azurerm_user_assigned_identity.workload["worker"].id
  }
  manual_trigger_config {
    parallelism              = 1
    replica_completion_count = 1
  }
  template {
    container {
      name   = "worker"
      image  = "${azurerm_container_registry.main.login_server}/enterprise-ai-worker:${var.release_image_tag}"
      cpu    = 0.5
      memory = "1Gi"
      dynamic "env" {
        for_each = toset(["APP_MODE", "LLM_PROVIDER", "OPENAI_MODEL", "OPENAI_EMBEDDING_MODEL", "SQL_SERVER", "SQL_DATABASE", "KEY_VAULT_URL", "LLM_SECRET_NAME", "APPLICATIONINSIGHTS_CONNECTION_STRING"])
        content {
          name  = env.value
          value = local.runtime_common[env.value]
        }
      }
      env {
        name  = "AZURE_CLIENT_ID"
        value = azurerm_user_assigned_identity.workload["worker"].client_id
      }
      env {
        name  = "BLOB_ACCOUNT_URL"
        value = azurerm_storage_account.app.primary_blob_endpoint
      }
      env {
        name  = "BLOB_CONTAINER"
        value = azurerm_storage_container.data["raw"].name
      }
      env {
        name  = "SEED_SAMPLE_DATA"
        value = "false"
      }
    }
  }
  depends_on = [azurerm_role_assignment.workload_acr_pull, azurerm_role_assignment.llm_secret_read, azurerm_role_assignment.worker_raw_read]
}

resource "azurerm_service_plan" "frontend" {
  count = var.enable_app_service ? 1 : 0

  name                = "asp-ai-${var.name_suffix}"
  location            = azurerm_resource_group.prod.location
  resource_group_name = azurerm_resource_group.prod.name
  os_type             = "Linux"
  sku_name            = "F1"
  tags                = var.tags
}

resource "azurerm_linux_web_app" "frontend" {
  count = var.enable_app_service ? 1 : 0

  name                = local.frontend_name
  location            = azurerm_resource_group.prod.location
  resource_group_name = azurerm_resource_group.prod.name
  service_plan_id     = azurerm_service_plan.frontend[0].id
  https_only          = true
  tags                = var.tags
  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.workload["frontend"].id]
  }
  site_config {
    always_on           = false
    ftps_state          = "Disabled"
    minimum_tls_version = "1.2"
    app_command_line    = "node server.js"
    application_stack {
      node_version = "22-lts"
    }
  }
  app_settings = {
    BACKEND_BASE_URL               = "https://${azurerm_container_app.backend.ingress[0].fqdn}"
    SCM_DO_BUILD_DURING_DEPLOYMENT = "false"
    WEBSITE_RUN_FROM_PACKAGE       = "1"
  }
  ftp_publish_basic_authentication_enabled       = false
  webdeploy_publish_basic_authentication_enabled = false
}

output "public_app_url" {
  value = var.enable_app_service ? "https://${azurerm_linux_web_app.frontend[0].default_hostname}" : "https://${azurerm_container_app.backend.ingress[0].fqdn}"
}
output "backend_url" {
  value = "https://${azurerm_container_app.backend.ingress[0].fqdn}"
}
output "etl_job_name" {
  value = azurerm_container_app_job.worker.name
}
output "frontend_app_name" {
  value = var.enable_app_service ? azurerm_linux_web_app.frontend[0].name : null
}
