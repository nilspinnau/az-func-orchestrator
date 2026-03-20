# -----------------------------------------------------------------------------
# User-Assigned Managed Identity
# -----------------------------------------------------------------------------
resource "azurerm_user_assigned_identity" "this" {
  name                = "id-orch-${var.name_suffix}"
  resource_group_name = var.resource_group_name
  location            = var.location
  tags                = var.tags
}

# -----------------------------------------------------------------------------
# VNet for Function App integration + private endpoints
# -----------------------------------------------------------------------------
resource "azurerm_virtual_network" "func" {
  name                = "vnet-orch-${var.name_suffix}"
  resource_group_name = var.resource_group_name
  location            = var.location
  address_space       = ["10.200.0.0/24"]
  tags                = var.tags
}

resource "azurerm_subnet" "func_integration" {
  name                 = "snet-func-integration"
  resource_group_name  = var.resource_group_name
  virtual_network_name = azurerm_virtual_network.func.name
  address_prefixes     = ["10.200.0.0/25"]

  delegation {
    name = "func-delegation"
    service_delegation {
      name = "Microsoft.App/environments"
      actions = [
        "Microsoft.Network/virtualNetworks/subnets/action",
      ]
    }
  }
}

resource "azurerm_subnet" "private_endpoints" {
  name                              = "snet-private-endpoints"
  resource_group_name               = var.resource_group_name
  virtual_network_name              = azurerm_virtual_network.func.name
  address_prefixes                  = ["10.200.0.128/25"]
  private_endpoint_network_policies = "Enabled"
}

# -----------------------------------------------------------------------------
# Network Security Groups — micro-segmentation (zero trust)
# -----------------------------------------------------------------------------
resource "azurerm_network_security_group" "func_integration" {
  name                = "nsg-func-integration-${var.name_suffix}"
  resource_group_name = var.resource_group_name
  location            = var.location
  tags                = var.tags
}

resource "azurerm_subnet_network_security_group_association" "func_integration" {
  subnet_id                 = azurerm_subnet.func_integration.id
  network_security_group_id = azurerm_network_security_group.func_integration.id
}

resource "azurerm_network_security_group" "private_endpoints" {
  name                = "nsg-private-endpoints-${var.name_suffix}"
  resource_group_name = var.resource_group_name
  location            = var.location
  tags                = var.tags
}

resource "azurerm_subnet_network_security_group_association" "private_endpoints" {
  subnet_id                 = azurerm_subnet.private_endpoints.id
  network_security_group_id = azurerm_network_security_group.private_endpoints.id
}

# -----------------------------------------------------------------------------
# Flex Consumption plan
# -----------------------------------------------------------------------------
resource "azurerm_service_plan" "func" {
  name                = "asp-orch-${var.name_suffix}"
  resource_group_name = var.resource_group_name
  location            = var.location
  os_type             = "Linux"
  sku_name            = "FC1"
  tags                = var.tags
}

# -----------------------------------------------------------------------------
# Application Insights + Log Analytics
# -----------------------------------------------------------------------------
resource "azurerm_log_analytics_workspace" "func" {
  name                = "law-orch-${var.name_suffix}"
  resource_group_name = var.resource_group_name
  location            = var.location
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = var.tags
}

resource "azurerm_application_insights" "func" {
  name                = "ai-orch-${var.name_suffix}"
  resource_group_name = var.resource_group_name
  location            = var.location
  workspace_id        = azurerm_log_analytics_workspace.func.id
  application_type    = "web"
  tags                = var.tags

  # Disable API key / instrumentation key auth — forces Entra ID
  local_authentication_disabled = true
}

# -----------------------------------------------------------------------------
# Function App – Flex Consumption, PowerShell 7.4
# -----------------------------------------------------------------------------
resource "azurerm_function_app_flex_consumption" "orchestrator" {
  name                = "func-orch-${var.name_suffix}"
  resource_group_name = var.resource_group_name
  location            = var.location
  service_plan_id     = azurerm_service_plan.func.id

  storage_container_type            = "blobContainer"
  storage_container_endpoint        = "${var.storage_blob_endpoint}${var.storage_deployment_container_name}"
  storage_authentication_type       = "UserAssignedIdentity"
  storage_user_assigned_identity_id = azurerm_user_assigned_identity.this.id

  virtual_network_subnet_id = azurerm_subnet.func_integration.id

  runtime_name    = "powershell"
  runtime_version = "7.4"

  maximum_instance_count = 2
  instance_memory_in_mb  = 2048

  https_only = true

  # Disable basic auth for deployment — forces Entra ID
  webdeploy_publish_basic_authentication_enabled = false

  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.this.id]
  }

  site_config {
    application_insights_connection_string = azurerm_application_insights.func.connection_string
    remote_debugging_enabled               = false
  }

  app_settings = {
    # Identity-based storage connection for the runtime
    "AzureWebJobsStorage"              = ""
    "AzureWebJobsStorage__accountName" = var.storage_account_name
    "AzureWebJobsStorage__credential"  = "managedidentity"
    "AzureWebJobsStorage__clientId"    = azurerm_user_assigned_identity.this.client_id

    # Managed identity client ID for the function code
    "AZURE_CLIENT_ID" = azurerm_user_assigned_identity.this.client_id

    # Durable Task hub name (referenced as %DURABLE_TASK_HUB_NAME% in host.json)
    "DURABLE_TASK_HUB_NAME" = var.durable_task_hub_name
  }

  tags = var.tags
}

# TODO: Add role assignments for your specific use case.
# Scope them as narrowly as possible (resource group > subscription).
# Examples:
#   - "Virtual Machine Contributor" on a specific resource group
#   - "Storage Blob Data Contributor" on a specific storage account
#   - Custom role with only the needed operations
