# Proof 22: the Azure side of the 5 Data-S2C sources.
# Only dev builds it (enable_sources = true in envs/dev.tfvars): test and prod would read the
# same outside systems, so the deploy doesn't build them three times.

variable "enable_sources" {
  description = "Build the lake and the source systems (dev only)"
  type        = bool
  default     = false
}

variable "run_eventhub" {
  description = "Event Hubs is billed by the hour: true only while testing the stream (Proof 08), then false again"
  type        = bool
  default     = false
}

variable "sql_location" {
  description = "Azure SQL can't be created in switzerlandnorth on this subscription; swedencentral works"
  type        = string
  default     = "swedencentral"
}

variable "admin_object_id" {
  description = "Your Entra object ID: SQL admin and lake reader. Comes from the GitHub secret ADMIN_OBJECT_ID."
  type        = string
  default     = ""
}

locals {
  tags = azurerm_resource_group.s2c.tags
  src  = var.enable_sources ? 1 : 0
  evh  = var.enable_sources && var.run_eventhub ? 1 : 0
}

# ---------- The lake: every source lands here (files pushed, ADF pulls, the stream's Capture)

resource "azurerm_storage_account" "lake" {
  count                           = local.src
  name                            = "stps2clake${var.env}"
  resource_group_name             = azurerm_resource_group.s2c.name
  location                        = var.location
  account_kind                    = "StorageV2"
  account_tier                    = "Standard"
  account_replication_type        = "LRS"
  is_hns_enabled                  = true  # ADLS Gen2: real folders
  shared_access_key_enabled       = false # Entra ID only, no account keys
  default_to_oauth_authentication = true
  allow_nested_items_to_be_public = false
  min_tls_version                 = "TLS1_2"
  tags                            = local.tags
}

resource "azurerm_storage_container" "zone" {
  for_each              = var.enable_sources ? toset(["landing", "quarantine"]) : toset([])
  name                  = each.key
  storage_account_id    = azurerm_storage_account.lake[0].id
  container_access_type = "private"
}

# Keys are off, so even you need a data role to browse the lake in the portal.
resource "azurerm_role_assignment" "admin_lake" {
  count                = var.enable_sources && var.admin_object_id != "" ? 1 : 0
  scope                = azurerm_storage_account.lake[0].id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = var.admin_object_id
  principal_type       = "User"
}

# ---------- Source 3: the warehouse system's database (Azure SQL, free offer)

resource "azurerm_mssql_server" "source" {
  count                         = local.src
  name                          = "sql-ps2c-source-${var.env}"
  resource_group_name           = azurerm_resource_group.s2c.name
  location                      = var.sql_location
  version                       = "12.0"
  minimum_tls_version           = "1.2"
  public_network_access_enabled = true
  tags                          = local.tags

  azuread_administrator { # Entra ID only: no SQL passwords anywhere
    login_username              = "ps2c-sql-admin"
    object_id                   = var.admin_object_id
    azuread_authentication_only = true
  }
}

resource "azurerm_mssql_firewall_rule" "azure_services" {
  count            = local.src
  name             = "AllowAzureServices"
  server_id        = azurerm_mssql_server.source[0].id
  start_ip_address = "0.0.0.0"
  end_ip_address   = "0.0.0.0"
}

# azurerm has no free-offer setting, so the database is made with azapi.
resource "azapi_resource" "source_db" {
  count     = local.src
  type      = "Microsoft.Sql/servers/databases@2025-01-01"
  name      = "sqldb-s2c-source" # the name Data-S2C's sql_source.py expects
  parent_id = azurerm_mssql_server.source[0].id
  location  = var.sql_location
  tags      = local.tags

  body = {
    sku = { name = "GP_S_Gen5", tier = "GeneralPurpose", family = "Gen5", capacity = 2 }
    properties = {
      useFreeLimit                = true
      freeLimitExhaustionBehavior = "AutoPause" # pauses instead of billing when the free limit is used
      maxSizeBytes                = 34359738368 # 32 GB, the free allowance
    }
  }
}

# ---------- Source 4: the Ariba Sourcing API (Azure Functions, Flex Consumption: billed per run)

resource "azurerm_storage_account" "api" {
  count                           = local.src
  name                            = "stps2capi${var.env}"
  resource_group_name             = azurerm_resource_group.s2c.name
  location                        = var.location
  account_kind                    = "StorageV2"
  account_tier                    = "Standard"
  account_replication_type        = "LRS"
  shared_access_key_enabled       = false
  default_to_oauth_authentication = true
  allow_nested_items_to_be_public = false
  min_tls_version                 = "TLS1_2"
  tags                            = local.tags
}

resource "azurerm_storage_container" "api_package" {
  count                 = local.src
  name                  = "app-package"
  storage_account_id    = azurerm_storage_account.api[0].id
  container_access_type = "private"
}

resource "azurerm_service_plan" "api" {
  count               = local.src
  name                = "asp-ps2c-api-${var.env}"
  resource_group_name = azurerm_resource_group.s2c.name
  location            = var.location
  os_type             = "Linux"
  sku_name            = "FC1" # Flex Consumption
  tags                = local.tags
}

resource "azurerm_function_app_flex_consumption" "api" {
  count               = local.src
  name                = "func-ps2c-ariba-${var.env}"
  resource_group_name = azurerm_resource_group.s2c.name
  location            = var.location
  service_plan_id     = azurerm_service_plan.api[0].id

  storage_container_type      = "blobContainer"
  storage_container_endpoint  = "${azurerm_storage_account.api[0].primary_blob_endpoint}${azurerm_storage_container.api_package[0].name}"
  storage_authentication_type = "SystemAssignedIdentity"

  runtime_name           = "python"
  runtime_version        = "3.12"
  instance_memory_in_mb  = 512 # the smallest size: the API returns 100 rows of JSON
  maximum_instance_count = 40  # a ceiling, not a reservation

  app_settings = {
    AzureWebJobsStorage__accountName = azurerm_storage_account.api[0].name
  }

  https_only                                     = true
  webdeploy_publish_basic_authentication_enabled = false # deploys use Entra ID, not publish passwords

  identity {
    type = "SystemAssigned"
  }

  site_config {
    minimum_tls_version = "1.2"
  }

  tags = local.tags
}

resource "azurerm_role_assignment" "api_storage" {
  count                = local.src
  scope                = azurerm_storage_account.api[0].id
  role_definition_name = "Storage Blob Data Owner"
  principal_id         = azurerm_function_app_flex_consumption.api[0].identity[0].principal_id
  principal_type       = "ServicePrincipal"
}

# ---------- Source 5: the supplier-risk stream (Event Hubs + Capture to landing)
# Billed by the hour: off (run_eventhub = false) except while you test it in Proof 08.

resource "azurerm_eventhub_namespace" "risk" {
  count                        = local.evh
  name                         = "evhns-ps2c-${var.env}"
  resource_group_name          = azurerm_resource_group.s2c.name
  location                     = var.location
  sku                          = "Standard" # Capture needs Standard
  capacity                     = 1
  local_authentication_enabled = false # Entra ID only, no SAS keys
  tags                         = local.tags

  identity {
    type = "SystemAssigned" # Capture writes to the lake with this identity
  }
}

resource "azurerm_role_assignment" "capture_to_landing" {
  count                = local.evh
  scope                = "${azurerm_storage_account.lake[0].id}/blobServices/default/containers/landing"
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = azurerm_eventhub_namespace.risk[0].identity[0].principal_id
  principal_type       = "ServicePrincipal"
}

# A new role takes minutes to work, and Capture tests its access when the hub is created.
resource "time_sleep" "capture_role" {
  count           = local.evh
  create_duration = "180s"
  triggers        = { role = azurerm_role_assignment.capture_to_landing[0].id }
}

resource "azurerm_eventhub" "risk_events" {
  count             = local.evh
  name              = "risk-events" # the name Data-S2C's send_risk_events.py sends to
  namespace_id      = azurerm_eventhub_namespace.risk[0].id
  partition_count   = 2
  message_retention = 1

  capture_description {
    enabled             = true
    encoding            = "Avro"
    interval_in_seconds = 60 # a file a minute at most
    size_limit_in_bytes = 10485760
    skip_empty_archives = true

    destination {
      name                        = "EventHubArchive.AzureBlockBlob"
      blob_container_name         = "landing"
      archive_name_format         = "supplier_risk/risk_events/{Year}/{Month}/{Day}/{Namespace}_{EventHub}_{PartitionId}_{Hour}{Minute}{Second}" # the data contract's landing path
      storage_account_id          = azurerm_storage_account.lake[0].id
      storage_authentication_type = "SystemAssigned"
    }
  }

  depends_on = [time_sleep.capture_role]
}
