output "website_url" {
  description = "Public URL of the static website."
  value       = azurerm_storage_account.web.primary_web_endpoint
}

output "function_app_name" {
  description = "Name of the function app (needed to deploy the code)."
  value       = azurerm_function_app_flex_consumption.func.name
}

output "function_base_url" {
  description = "Base URL of the function app's HTTP endpoints."
  value       = "https://${azurerm_function_app_flex_consumption.func.default_hostname}/api"
}

output "resource_group_name" {
  description = "Resource group that holds everything from this lab."
  value       = azurerm_resource_group.lab3.name
}