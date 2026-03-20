variable "subscription_id" {
  description = "Azure subscription ID to deploy into"
  type        = string
}

variable "resource_group_name" {
  description = "Name of the resource group for persistent infrastructure"
  type        = string
  default     = "rg-orchestrator"
}

variable "location" {
  description = "Azure region for all resources"
  type        = string
  default     = "germanywestcentral"
}

variable "durable_task_hub_name" {
  description = "Name of the Durable Task hub. Must be unique per deployment."
  type        = string
  default     = "orchestrator"

  validation {
    condition     = can(regex("^[a-zA-Z0-9]+$", var.durable_task_hub_name))
    error_message = "durable_task_hub_name must contain only alphanumeric characters."
  }
}

variable "tags" {
  description = "Tags to apply to all resources"
  type        = map(string)
  default     = {}
}
