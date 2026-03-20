terraform {
  required_version = ">= 1.5.0"

  # Configure a backend for shared state. Example for Azure Storage:
  # backend "azurerm" {
  #   resource_group_name  = "rg-terraform-state"
  #   storage_account_name = "stterraformstate"
  #   container_name       = "tfstate"
  #   key                  = "orchestrator.tfstate"
  #   use_azuread_auth     = true
  # }

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.5"
    }
  }
}

provider "azurerm" {
  features {}

  subscription_id     = var.subscription_id
  storage_use_azuread = true
  use_oidc            = true
}

resource "random_string" "suffix" {
  length  = 6
  special = false
  upper   = false
}

locals {
  name_suffix = random_string.suffix.result
  tags = merge(var.tags, {
    managed = "terraform"
  })
}

# Resource group for all persistent infrastructure
resource "azurerm_resource_group" "main" {
  name     = var.resource_group_name
  location = var.location
  tags     = local.tags
}

# Function App orchestrator
module "function_app" {
  source = "./modules/function-app"

  resource_group_name   = azurerm_resource_group.main.name
  location              = azurerm_resource_group.main.location
  name_suffix           = local.name_suffix
  durable_task_hub_name = var.durable_task_hub_name
  tags                  = local.tags

  storage_account_name              = module.storage.storage_account_name
  storage_blob_endpoint             = module.storage.primary_blob_endpoint
  storage_deployment_container_name = module.storage.deployment_container_name
}

# Storage account with private endpoints and RBAC
module "storage" {
  source = "./modules/storage"

  resource_group_name    = azurerm_resource_group.main.name
  location               = azurerm_resource_group.main.location
  name_suffix            = local.name_suffix
  virtual_network_id     = module.function_app.virtual_network_id
  private_endpoint_subnet_id = module.function_app.private_endpoint_subnet_id
  identity_principal_id  = module.function_app.managed_identity_principal_id
  tags                   = local.tags
}
