# -----------------------------------------------------------------------------
# Storage Account – function runtime (private, no public access)
# -----------------------------------------------------------------------------
resource "azurerm_storage_account" "func" {
  name                            = "stfuncor${var.name_suffix}"
  resource_group_name             = var.resource_group_name
  location                        = var.location
  account_tier                    = "Standard"
  account_replication_type        = "LRS"
  tags                            = var.tags

  # Encryption
  min_tls_version                 = "TLS1_2"
  https_traffic_only_enabled      = true
  infrastructure_encryption_enabled = true

  # Access control
  shared_access_key_enabled       = false
  default_to_oauth_authentication = true
  allow_nested_items_to_be_public = false
  public_network_access_enabled   = false
  cross_tenant_replication_enabled = false

  # Soft delete for data protection
  blob_properties {
    delete_retention_policy {
      days = 7
    }
    container_delete_retention_policy {
      days = 7
    }
  }

  # Defense-in-depth: deny all public network traffic even if public access is re-enabled
  network_rules {
    default_action = "Deny"
    bypass         = ["None"]
  }
}

resource "azurerm_storage_container" "deployments" {
  name               = "function-releases"
  storage_account_id = azurerm_storage_account.func.id
}

# -----------------------------------------------------------------------------
# Private DNS Zones for Storage (blob, table, queue)
# -----------------------------------------------------------------------------
locals {
  storage_dns_zones = {
    blob  = "privatelink.blob.core.windows.net"
    table = "privatelink.table.core.windows.net"
    queue = "privatelink.queue.core.windows.net"
  }
}

resource "azurerm_private_dns_zone" "storage" {
  for_each            = local.storage_dns_zones
  name                = each.value
  resource_group_name = var.resource_group_name
  tags                = var.tags
}

resource "azurerm_private_dns_zone_virtual_network_link" "storage" {
  for_each              = local.storage_dns_zones
  name                  = "link-${each.key}"
  resource_group_name   = var.resource_group_name
  private_dns_zone_name = azurerm_private_dns_zone.storage[each.key].name
  virtual_network_id    = var.virtual_network_id
}

# -----------------------------------------------------------------------------
# Private Endpoints for storage account (blob, table, queue)
# -----------------------------------------------------------------------------
resource "azurerm_private_endpoint" "storage" {
  for_each            = local.storage_dns_zones
  name                = "pe-funcst-${each.key}-${var.name_suffix}"
  resource_group_name = var.resource_group_name
  location            = var.location
  subnet_id           = var.private_endpoint_subnet_id
  tags                = var.tags

  private_service_connection {
    name                           = "psc-funcst-${each.key}"
    private_connection_resource_id = azurerm_storage_account.func.id
    subresource_names              = [each.key]
    is_manual_connection           = false
  }

  private_dns_zone_group {
    name                 = "default"
    private_dns_zone_ids = [azurerm_private_dns_zone.storage[each.key].id]
  }
}

# -----------------------------------------------------------------------------
# Role Assignments — least privilege
# -----------------------------------------------------------------------------

# Storage Blob Data Contributor – deployment + runtime blobs
resource "azurerm_role_assignment" "storage_blob" {
  scope                = azurerm_storage_account.func.id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = var.identity_principal_id
}

# Storage Table Data Contributor – durable task hub state
resource "azurerm_role_assignment" "storage_table" {
  scope                = azurerm_storage_account.func.id
  role_definition_name = "Storage Table Data Contributor"
  principal_id         = var.identity_principal_id
}

# Storage Queue Data Contributor – durable task hub queues
resource "azurerm_role_assignment" "storage_queue" {
  scope                = azurerm_storage_account.func.id
  role_definition_name = "Storage Queue Data Contributor"
  principal_id         = var.identity_principal_id
}
