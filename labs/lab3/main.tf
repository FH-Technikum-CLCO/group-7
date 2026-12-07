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

resource "azurerm_storage_account" "web" {
  name                     = "st${var.prefix}web${random_string.suffix.result}"
  resource_group_name      = azurerm_resource_group.lab3.name
  location                 = azurerm_resource_group.lab3.location
  account_tier             = "Standard"
  account_replication_type = "LRS"
  account_kind             = "StorageV2"
  min_tls_version          = "TLS1_2"
  tags                     = var.tags
}

resource "azurerm_storage_account_static_website" "web" {
  storage_account_id = azurerm_storage_account.web.id
  index_document     = "index.html"
  error_404_document = "index.html"
}

resource "azurerm_storage_blob" "index" {
  name                 = "index.html"
  storage_container_id = "${azurerm_storage_account.web.id}/blobServices/default/containers/$web"
  type                 = "Block"
  content_type         = "text/html; charset=utf-8"
  source               = "${path.module}/web/index.html"
  content_md5          = filemd5("${path.module}/web/index.html")

  depends_on = [azurerm_storage_account_static_website.web]
}