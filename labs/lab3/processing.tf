# --- Receipt photos: private storage, direct browser upload via SAS ---------

# Separate from the public website storage: photos are never public.
# Keys disabled → uploads only work with a user delegation SAS that the
# function creates with its managed identity (valid 5 minutes, write-only).
resource "azurerm_storage_account" "photos" {
  name                            = "st${var.prefix}img${random_string.suffix.result}"
  resource_group_name             = azurerm_resource_group.lab3.name
  location                        = azurerm_resource_group.lab3.location
  account_tier                    = "Standard"
  account_replication_type        = "LRS"
  min_tls_version                 = "TLS1_2"
  shared_access_key_enabled       = false
  allow_nested_items_to_be_public = false

  blob_properties {
    # The browser uploads directly to storage, so the website's origin
    # must be allowed to send PUT requests here.
    cors_rule {
      allowed_origins    = [trimsuffix(azurerm_storage_account.web.primary_web_endpoint, "/")]
      allowed_methods    = ["PUT", "OPTIONS"]
      allowed_headers    = ["*"]
      exposed_headers    = ["*"]
      max_age_in_seconds = 3600
    }
  }

  tags = var.tags
}

resource "azurerm_storage_container" "photos" {
  name                  = "receipts"
  storage_account_id    = azurerm_storage_account.photos.id
  container_access_type = "private"
}

# Privacy + cost: photos are only needed for processing; delete after 7 days.
resource "azurerm_storage_management_policy" "photos" {
  storage_account_id = azurerm_storage_account.photos.id

  rule {
    name    = "delete-photos-after-7-days"
    enabled = true

    filters {
      blob_types = ["blockBlob"]
    }

    actions {
      base_blob {
        delete_after_days_since_modification_greater_than = 7
      }
    }
  }
}

# --- Document Intelligence (prebuilt receipt model) -------------------------

# F0 = free tier (500 pages/month). custom_subdomain_name is required for
# Entra ID (identity) authentication; local_auth_enabled = false disables keys.
resource "azurerm_cognitive_account" "docintel" {
  name                  = "docintel-${var.prefix}-${random_string.suffix.result}"
  resource_group_name   = azurerm_resource_group.lab3.name
  location              = var.docintel_location
  kind                  = "FormRecognizer"
  sku_name              = "F0"
  custom_subdomain_name = "docintel-${var.prefix}-${random_string.suffix.result}"
  local_auth_enabled    = false
  tags                  = var.tags
}

# --- Permissions for the function's managed identity -------------------------

# Read photos + create user delegation keys for the upload SAS.
resource "azurerm_role_assignment" "func_photos" {
  scope                = azurerm_storage_account.photos.id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = azurerm_function_app_flex_consumption.func.identity[0].principal_id
  principal_type       = "ServicePrincipal"
}

# Call the Document Intelligence API.
resource "azurerm_role_assignment" "func_docintel" {
  scope                = azurerm_cognitive_account.docintel.id
  role_definition_name = "Cognitive Services User"
  principal_id         = azurerm_function_app_flex_consumption.func.identity[0].principal_id
  principal_type       = "ServicePrincipal"
}
