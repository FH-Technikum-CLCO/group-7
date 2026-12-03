output "website_url" {
  description = "Public URL of the static website."
  value       = azurerm_storage_account.web.primary_web_endpoint
}

output "storage_account_name" {
  description = "Name of the storage account that hosts the website."
  value       = azurerm_storage_account.web.name
}

output "resource_group_name" {
  description = "Resource group that holds everything from this lab."
  value       = azurerm_resource_group.lab2.name
}
