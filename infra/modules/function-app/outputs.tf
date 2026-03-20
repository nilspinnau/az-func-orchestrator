output "function_app_name" {
  description = "Name of the Function App"
  value       = azurerm_function_app_flex_consumption.orchestrator.name
}

output "function_app_url" {
  description = "Default hostname of the Function App"
  value       = "https://${azurerm_function_app_flex_consumption.orchestrator.default_hostname}"
}

output "managed_identity_principal_id" {
  description = "Principal ID of the user-assigned managed identity"
  value       = azurerm_user_assigned_identity.this.principal_id
}

output "managed_identity_client_id" {
  description = "Client ID of the user-assigned managed identity"
  value       = azurerm_user_assigned_identity.this.client_id
}

output "virtual_network_id" {
  description = "ID of the VNet"
  value       = azurerm_virtual_network.func.id
}

output "private_endpoint_subnet_id" {
  description = "ID of the private endpoint subnet"
  value       = azurerm_subnet.private_endpoints.id
}
