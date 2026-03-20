variable "resource_group_name" {
  description = "Name of the resource group"
  type        = string
}

variable "location" {
  description = "Azure region"
  type        = string
}

variable "name_suffix" {
  description = "Random suffix for unique naming"
  type        = string
}

variable "durable_task_hub_name" {
  description = "Durable Task hub name"
  type        = string
  default     = "orchestrator"
}

variable "storage_account_name" {
  description = "Name of the storage account for the function runtime"
  type        = string
}

variable "storage_blob_endpoint" {
  description = "Primary blob endpoint of the storage account"
  type        = string
}

variable "storage_deployment_container_name" {
  description = "Name of the blob container for function deployments"
  type        = string
}

variable "tags" {
  description = "Tags to apply to resources"
  type        = map(string)
  default     = {}
}
