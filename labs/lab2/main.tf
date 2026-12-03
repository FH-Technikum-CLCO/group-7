# Storage account names are global, so a random suffix keeps the name unique.
resource "random_string" "suffix" {
  length  = 6
  upper   = false
  special = false
}

resource "azurerm_resource_group" "lab2" {
  name     = "rg-${var.prefix}"
  location = var.location
  tags     = var.tags
}

# Cheapest option: Standard performance, locally redundant storage.
resource "azurerm_storage_account" "web" {
  name                     = "st${var.prefix}${random_string.suffix.result}"
  resource_group_name      = azurerm_resource_group.lab2.name
  location                 = azurerm_resource_group.lab2.location
  account_tier             = "Standard"
  account_replication_type = "LRS"
  account_kind             = "StorageV2"
  min_tls_version          = "TLS1_2"
  tags                     = var.tags
}

# Static website hosting: Azure serves the $web container over HTTPS.
resource "azurerm_storage_account_static_website" "web" {
  storage_account_id = azurerm_storage_account.web.id
  index_document     = "index.html"
  error_404_document = "index.html"
}

# Enabling the static website creates the $web container; azurerm 5 addresses
# containers by their Azure resource ID.
resource "azurerm_storage_blob" "index" {
  name                 = "index.html"
  storage_container_id = "${azurerm_storage_account.web.id}/blobServices/default/containers/$web"
  type                 = "Block"
  content_type         = "text/html; charset=utf-8"
  source               = "${path.module}/site/index.html"
  content_md5          = filemd5("${path.module}/site/index.html")

  depends_on = [azurerm_storage_account_static_website.web]
}
