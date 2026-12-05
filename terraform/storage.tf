resource "azurerm_storage_account" "app" {
  name                            = "juniaaiprod${var.name_suffix}"
  resource_group_name             = azurerm_resource_group.prod.name
  location                        = azurerm_resource_group.prod.location
  account_kind                    = "StorageV2"
  account_tier                    = "Standard"
  account_replication_type        = "LRS"
  access_tier                     = "Hot"
  min_tls_version                 = "TLS1_2"
  https_traffic_only_enabled      = true
  allow_nested_items_to_be_public = false
  shared_access_key_enabled       = false
  default_to_oauth_authentication = true
  public_network_access_enabled   = true
  tags                            = var.tags

  network_rules {
    default_action             = "Deny"
    bypass                     = ["None"]
    ip_rules                   = var.operator_public_ip == "" ? [] : [var.operator_public_ip]
    virtual_network_subnet_ids = [azurerm_subnet.app.id]
  }

  blob_properties {
    versioning_enabled = true
    delete_retention_policy {
      days = 7
    }
    container_delete_retention_policy {
      days = 7
    }
  }
}

resource "azurerm_storage_container" "data" {
  for_each              = toset(["raw", "processed", "temporary"])
  name                  = each.key
  storage_account_id    = azurerm_storage_account.app.id
  container_access_type = "private"
}

resource "azurerm_storage_management_policy" "app" {
  storage_account_id = azurerm_storage_account.app.id

  rule {
    name    = "CoolArchivedData"
    enabled = true
    filters {
      prefix_match = ["raw/archive/"]
      blob_types   = ["blockBlob"]
    }
    actions {
      base_blob {
        tier_to_cool_after_days_since_modification_greater_than = 30
      }
    }
  }

  rule {
    name    = "DeleteTemporaryFiles"
    enabled = true
    filters {
      prefix_match = ["temporary/"]
      blob_types   = ["blockBlob"]
    }
    actions {
      base_blob {
        delete_after_days_since_modification_greater_than = 7
      }
    }
  }

  rule {
    name    = "ExpireOldVersions"
    enabled = true
    filters {
      blob_types = ["blockBlob"]
    }
    actions {
      version {
        delete_after_days_since_creation = 14
      }
      snapshot {
        delete_after_days_since_creation_greater_than = 14
      }
    }
  }
}

resource "azurerm_role_assignment" "operator_blob" {
  scope                = azurerm_storage_account.app.id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = var.operator_object_id
}
