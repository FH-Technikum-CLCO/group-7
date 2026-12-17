# Storage account names are global, so a random suffix keeps them unique
resource "random_string" "suffix" {
  length  = 6
  upper   = false
  special = false
}

resource "azurerm_resource_group" "lab3" {
  name     = "rg-${var.prefix}"
  location = var.location
  tags     = var.tags
}

# Frontend: static website 

# Checkov CKV_AZURE_59 / CKV2_AZURE_47: no anonymous blob access.
# The static website ($web) is still served through the web endpoint.
resource "azurerm_storage_account" "web" {
  name                            = "st${var.prefix}web${random_string.suffix.result}"
  resource_group_name             = azurerm_resource_group.lab3.name
  location                        = azurerm_resource_group.lab3.location
  account_tier                    = "Standard"
  account_replication_type        = "LRS"
  account_kind                    = "StorageV2"
  min_tls_version                 = "TLS1_2"
  allow_nested_items_to_be_public = false
  tags                            = var.tags
}

resource "azurerm_storage_account_static_website" "web" {
  storage_account_id = azurerm_storage_account.web.id
  index_document     = "index.html"
  error_404_document = "index.html"
}

# Who is running Terraform right now (the pipeline identity in CI).
data "azurerm_client_config" "current" {}

# Uploading index.html is a data-plane call. With Entra ID auth
# (storage_use_azuread = true) the caller needs a data role on this account.
resource "azurerm_role_assignment" "deployer_web" {
  scope                = azurerm_storage_account.web.id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = data.azurerm_client_config.current.object_id
  # Required by the ABAC condition on the pipeline's RBAC Administrator role:
  # the pipeline may only assign roles to service principals.
  principal_type = "ServicePrincipal"
}
# Render the page with the real function URL (no hard-coded URLs in the HTML).
locals {
  index_html = templatefile("${path.module}/web/index.html.tftpl", {
    api_base = "https://${azurerm_function_app_flex_consumption.func.default_hostname}/api"
  })
}

resource "azurerm_storage_blob" "index" {
  name                 = "index.html"
  storage_container_id = "${azurerm_storage_account.web.id}/blobServices/default/containers/$web"
  type                 = "Block"
  content_type         = "text/html; charset=utf-8"
  source_content       = local.index_html
  content_md5          = md5(local.index_html)

  depends_on = [
    azurerm_storage_account_static_website.web,
    azurerm_role_assignment.deployer_web,
  ]
}

# Static assets: uploaded as they are (no templating).
locals {
  static_files = {
    "styles.css" = "text/css; charset=utf-8"
    "app.js"     = "text/javascript; charset=utf-8"
  }
}

resource "azurerm_storage_blob" "static" {
  for_each = local.static_files

  name                 = each.key
  storage_container_id = "${azurerm_storage_account.web.id}/blobServices/default/containers/$web"
  type                 = "Block"
  content_type         = each.value
  source               = "${path.module}/web/${each.key}"
  content_md5          = filemd5("${path.module}/web/${each.key}")

  depends_on = [
    azurerm_storage_account_static_website.web,
    azurerm_role_assignment.deployer_web,
  ]
}

# --- Monitoring -----------------------------------------------------------

# Log Analytics stores the logs; Application Insights shows requests,
# errors and durations on top of it.
resource "azurerm_log_analytics_workspace" "main" {
  name                = "log-${var.prefix}"
  resource_group_name = azurerm_resource_group.lab3.name
  location            = azurerm_resource_group.lab3.location
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = var.tags
}

resource "azurerm_application_insights" "main" {
  name                = "appi-${var.prefix}"
  resource_group_name = azurerm_resource_group.lab3.name
  location            = azurerm_resource_group.lab3.location
  workspace_id        = azurerm_log_analytics_workspace.main.id
  application_type    = "web"
  tags                = var.tags
}

# --- Backend: function app (Flex Consumption) ------------------------------

# Separate storage for the function: holds the code package and the host's
# internal data. Access keys are disabled, so only identities with an RBAC
# role can get in: no secret exists that could leak.
resource "azurerm_storage_account" "func" {
  name                            = "st${var.prefix}fn${random_string.suffix.result}"
  resource_group_name             = azurerm_resource_group.lab3.name
  location                        = azurerm_resource_group.lab3.location
  account_tier                    = "Standard"
  account_replication_type        = "LRS"
  min_tls_version                 = "TLS1_2"
  shared_access_key_enabled       = false
  allow_nested_items_to_be_public = false
  tags                            = var.tags
}

resource "azurerm_storage_container" "deploy" {
  name                  = "function-releases"
  storage_account_id    = azurerm_storage_account.func.id
  container_access_type = "private"
}

# FC1 = Flex Consumption: pay per execution, scales to zero when idle.
resource "azurerm_service_plan" "func" {
  name                = "asp-${var.prefix}"
  resource_group_name = azurerm_resource_group.lab3.name
  location            = azurerm_resource_group.lab3.location
  os_type             = "Linux"
  sku_name            = "FC1"
  tags                = var.tags
}

resource "azurerm_function_app_flex_consumption" "func" {
  name                = "func-${var.prefix}-${random_string.suffix.result}"
  resource_group_name = azurerm_resource_group.lab3.name
  location            = azurerm_resource_group.lab3.location
  service_plan_id     = azurerm_service_plan.func.id

  # Where the code package lives, and how the app logs in there:
  # with its own managed identity, not with a key.
  storage_container_type      = "blobContainer"
  storage_container_endpoint  = "${azurerm_storage_account.func.primary_blob_endpoint}${azurerm_storage_container.deploy.name}"
  storage_authentication_type = "SystemAssignedIdentity"

  runtime_name    = "python"
  runtime_version = var.python_version

  # Cost cap: at most 40 instances (the minimum Flex allows), 2 GB each.
  maximum_instance_count = 40
  instance_memory_in_mb  = 2048

  identity {
    type = "SystemAssigned"
  }

  app_settings = {
    # Host storage via identity: only the account name, no connection string.
    AzureWebJobsStorage__accountName = azurerm_storage_account.func.name

    COSMOS_ENDPOINT  = azurerm_cosmosdb_account.main.endpoint
    COSMOS_DATABASE  = azurerm_cosmosdb_sql_database.receipts.name
    COSMOS_CONTAINER = azurerm_cosmosdb_sql_container.items.name

    PHOTOS_ACCOUNT_URL = azurerm_storage_account.photos.primary_blob_endpoint
    PHOTOS_CONTAINER   = azurerm_storage_container.photos.name
    DOCINTEL_ENDPOINT  = azurerm_cognitive_account.docintel.endpoint
  }

  site_config {
    application_insights_connection_string = azurerm_application_insights.main.connection_string

    # Only our own website may call the API from a browser.
    cors {
      allowed_origins = [trimsuffix(azurerm_storage_account.web.primary_web_endpoint, "/")]
    }
  }

  tags = var.tags
}

# The function's identity may read/write its own storage (code package + host data).
resource "azurerm_role_assignment" "func_storage" {
  scope                = azurerm_storage_account.func.id
  role_definition_name = "Storage Blob Data Owner"
  principal_id         = azurerm_function_app_flex_consumption.func.identity[0].principal_id
  principal_type       = "ServicePrincipal"
}
