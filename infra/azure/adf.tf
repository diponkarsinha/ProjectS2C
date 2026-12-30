# Proof 21: Data Factory pulls the 2 sources that don't push: the Ariba API and the WMS database.
# Dev only, like the sources (local.src). No passwords: ADF logs in with its own managed identity;
# the API's function key sits in Key Vault and ADF reads it there at run time.

data "azurerm_client_config" "current" {}

# ---------- Key Vault: holds the API key (the one secret a real source would have)

resource "azurerm_key_vault" "main" {
  count                      = local.src
  name                       = "kv-ps2c-${var.env}"
  resource_group_name        = azurerm_resource_group.s2c.name
  location                   = var.location
  tenant_id                  = data.azurerm_client_config.current.tenant_id
  sku_name                   = "standard"
  rbac_authorization_enabled = true # roles, not access policies
  soft_delete_retention_days = 7
  purge_protection_enabled   = false # true would block re-creating it for days after a teardown
  tags                       = local.tags
}

resource "azurerm_role_assignment" "kv_admin" {
  count                = var.enable_sources && var.admin_object_id != "" ? 1 : 0
  scope                = azurerm_key_vault.main[0].id
  role_definition_name = "Key Vault Administrator"
  principal_id         = var.admin_object_id
  principal_type       = "User"
}

# The Terraform robot writes the secret below, so it needs to be allowed to.
resource "azurerm_role_assignment" "kv_robot" {
  count                = local.src
  scope                = azurerm_key_vault.main[0].id
  role_definition_name = "Key Vault Secrets Officer"
  principal_id         = data.azurerm_client_config.current.object_id
}

resource "time_sleep" "kv_robot" {
  count           = local.src
  create_duration = "60s"
  triggers        = { role = azurerm_role_assignment.kv_robot[0].id }
}

data "azurerm_function_app_host_keys" "api" {
  count               = local.src
  name                = azurerm_function_app_flex_consumption.api[0].name
  resource_group_name = azurerm_resource_group.s2c.name
}

resource "azurerm_key_vault_secret" "api_key" {
  count        = local.src
  name         = "ariba-api-key"
  value        = data.azurerm_function_app_host_keys.api[0].default_function_key
  key_vault_id = azurerm_key_vault.main[0].id
  content_type = "x-functions-key for the Ariba API"

  depends_on = [time_sleep.kv_robot]
}

# ---------- The Data Factory and its rights

resource "azurerm_data_factory" "main" {
  count                  = local.src
  name                   = "adf-ps2c-${var.env}"
  resource_group_name    = azurerm_resource_group.s2c.name
  location               = var.location
  public_network_enabled = true
  tags                   = local.tags

  identity {
    type = "SystemAssigned"
  }
}

resource "azurerm_role_assignment" "adf_landing" {
  count                = local.src
  scope                = "${azurerm_storage_account.lake[0].id}/blobServices/default/containers/landing"
  role_definition_name = "Storage Blob Data Contributor" # write to landing only
  principal_id         = azurerm_data_factory.main[0].identity[0].principal_id
  principal_type       = "ServicePrincipal"
}

resource "azurerm_role_assignment" "adf_kv" {
  count                = local.src
  scope                = azurerm_key_vault.main[0].id
  role_definition_name = "Key Vault Secrets User" # read secrets, nothing else
  principal_id         = azurerm_data_factory.main[0].identity[0].principal_id
  principal_type       = "ServicePrincipal"
}

# ---------- Linked services: how ADF reaches each system

resource "azurerm_data_factory_linked_service_data_lake_storage_gen2" "lake" {
  count                = local.src
  name                 = "ls_lake"
  data_factory_id      = azurerm_data_factory.main[0].id
  url                  = azurerm_storage_account.lake[0].primary_dfs_endpoint
  use_managed_identity = true
}

resource "azurerm_data_factory_linked_service_key_vault" "main" {
  count           = local.src
  name            = "ls_key_vault"
  data_factory_id = azurerm_data_factory.main[0].id
  key_vault_id    = azurerm_key_vault.main[0].id
}

resource "azurerm_data_factory_linked_custom_service" "ariba_api" {
  count           = local.src
  name            = "ls_ariba_api"
  data_factory_id = azurerm_data_factory.main[0].id
  type            = "RestService"
  type_properties_json = jsonencode({
    url                               = "https://${azurerm_function_app_flex_consumption.api[0].default_hostname}/api/"
    enableServerCertificateValidation = true
    authenticationType                = "Anonymous"
    authHeaders = {
      "x-functions-key" = { # read from Key Vault at run time
        type       = "AzureKeyVaultSecret"
        store      = { referenceName = azurerm_data_factory_linked_service_key_vault.main[0].name, type = "LinkedServiceReference" }
        secretName = azurerm_key_vault_secret.api_key[0].name
      }
    }
  })
}

resource "azurerm_data_factory_linked_service_azure_sql_database" "source" {
  count                = local.src
  name                 = "ls_sql_source"
  data_factory_id      = azurerm_data_factory.main[0].id
  use_managed_identity = true
  connection_string    = "Data Source=${azurerm_mssql_server.source[0].fully_qualified_domain_name};Initial Catalog=sqldb-s2c-source;Encrypt=True;Connection Timeout=60"
}

# ---------- Datasets: the shape of what is read and written

locals {
  lake_location = {
    type       = "AzureBlobFSLocation"
    fileSystem = "landing"
    folderPath = { value = "@dataset().folder", type = "Expression" }
    fileName   = { value = "@dataset().file", type = "Expression" }
  }
  lake_params = { folder = "String", file = "String" }
  today       = "formatDateTime(utcnow(), 'yyyy/MM/dd')"
}

resource "azurerm_data_factory_custom_dataset" "lake_json" {
  count                = local.src
  name                 = "ds_lake_json"
  data_factory_id      = azurerm_data_factory.main[0].id
  type                 = "Json"
  parameters           = local.lake_params
  type_properties_json = jsonencode({ location = local.lake_location })

  linked_service {
    name = azurerm_data_factory_linked_service_data_lake_storage_gen2.lake[0].name
  }
}

resource "azurerm_data_factory_custom_dataset" "lake_parquet" {
  count                = local.src
  name                 = "ds_lake_parquet"
  data_factory_id      = azurerm_data_factory.main[0].id
  type                 = "Parquet"
  parameters           = local.lake_params
  type_properties_json = jsonencode({ location = local.lake_location, compressionCodec = "snappy" })

  linked_service {
    name = azurerm_data_factory_linked_service_data_lake_storage_gen2.lake[0].name
  }
}

resource "azurerm_data_factory_custom_dataset" "ariba_api_requests" {
  count                = local.src
  name                 = "ds_ariba_api_requests"
  data_factory_id      = azurerm_data_factory.main[0].id
  type                 = "RestResource"
  type_properties_json = jsonencode({ relativeUrl = "requests?page={page}" })

  linked_service {
    name = azurerm_data_factory_linked_custom_service.ariba_api[0].name
  }
}

resource "azurerm_data_factory_custom_dataset" "sql_source" {
  count                = local.src
  name                 = "ds_sql_source"
  data_factory_id      = azurerm_data_factory.main[0].id
  type                 = "AzureSqlTable"
  type_properties_json = jsonencode({})

  linked_service {
    name = azurerm_data_factory_linked_service_azure_sql_database.source[0].name
  }
}

# ---------- Pipeline 1: page through the API until a page is empty

resource "azurerm_data_factory_pipeline" "pull_ariba_api" {
  count           = local.src
  name            = "pl_pull_ariba_api"
  data_factory_id = azurerm_data_factory.main[0].id
  description     = "Page through the Ariba requests API until an empty page; write the pages to landing/ariba_sourcing/requests/yyyy/mm/dd/."
  activities_json = jsonencode([{
    name   = "copy_api_pages"
    type   = "Copy"
    policy = { timeout = "0.00:30:00", retry = 2, retryIntervalInSeconds = 60 } # the first call may wake a cold Function
    inputs = [{ referenceName = azurerm_data_factory_custom_dataset.ariba_api_requests[0].name, type = "DatasetReference" }]
    outputs = [{
      referenceName = azurerm_data_factory_custom_dataset.lake_json[0].name
      type          = "DatasetReference"
      parameters = {
        folder = "@concat('ariba_sourcing/requests/', ${local.today})"
        file   = "@concat('ariba_api_requests_', formatDateTime(utcnow(), 'yyyyMMdd'), '.json')" # one file a day: a re-run overwrites it
      }
    }]
    typeProperties = {
      source = {
        type               = "RestSource"
        httpRequestTimeout = "00:01:40"
        paginationRules = {
          "QueryParameters.{page}" = "RANGE:1::1"
          "EndCondition:$.result"  = "Empty"
        }
      }
      sink = {
        type           = "JsonSink"
        storeSettings  = { type = "AzureBlobFSWriteSettings" }
        formatSettings = { type = "JsonWriteSettings", filePattern = "setOfObjects" }
      }
    }
  }])
}

# ---------- Pipeline 2: copy the WMS table (full copy; Proof 11 makes it incremental)

resource "azurerm_data_factory_pipeline" "copy_sql" {
  count           = local.src
  name            = "pl_copy_sql"
  data_factory_id = azurerm_data_factory.main[0].id
  description     = "Copy dbo.goods_receipts to landing/wms/goods_receipts/yyyy/mm/dd/ as Parquet."
  activities_json = jsonencode([{
    name   = "copy_goods_receipts"
    type   = "Copy"
    policy = { timeout = "0.00:30:00", retry = 2, retryIntervalInSeconds = 60 } # the free database may be resuming
    inputs = [{ referenceName = azurerm_data_factory_custom_dataset.sql_source[0].name, type = "DatasetReference" }]
    outputs = [{
      referenceName = azurerm_data_factory_custom_dataset.lake_parquet[0].name
      type          = "DatasetReference"
      parameters = {
        folder = "@concat('wms/goods_receipts/', ${local.today})"
        file   = "@concat('goods_receipts_', formatDateTime(utcnow(), 'yyyyMMdd'), '.parquet')"
      }
    }]
    typeProperties = {
      source = { type = "AzureSqlSource", sqlReaderQuery = "select * from dbo.goods_receipts" }
      sink   = { type = "ParquetSink", storeSettings = { type = "AzureBlobFSWriteSettings" } }
    }
  }])
}
