output "storage_account_name" {
  description = "Name of the storage account"
  value       = azurerm_storage_account.func.name
}

output "storage_account_id" {
  description = "ID of the storage account"
  value       = azurerm_storage_account.func.id
}

output "primary_blob_endpoint" {
  description = "Primary blob endpoint of the storage account"
  value       = azurerm_storage_account.func.primary_blob_endpoint
}

output "deployment_container_name" {
  description = "Name of the function deployment container"
  value       = azurerm_storage_container.deployments.name
}
