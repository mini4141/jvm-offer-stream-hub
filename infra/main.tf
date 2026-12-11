data "azurerm_client_config" "current" {}

resource "random_string" "sfx" {
  length  = 5
  upper   = false
  special = false
}

resource "random_password" "pg" {
  length  = 24
  special = false
}

locals {
  sfx  = random_string.sfx.result
  tags = { Project = "jvm-offer-stream-hub", Ephemeral = "true", ManagedBy = "terraform", Owner = "alvieirvansyah" }
}

resource "azurerm_resource_group" "rg" {
  name     = "rg-jvm-offer-stream-hub"
  location = var.location
  tags     = local.tags
}

# ---------- registry and cluster ----------
resource "azurerm_container_registry" "acr" {
  name                = "acrjvmoffer${local.sfx}"
  resource_group_name = azurerm_resource_group.rg.name
  location            = var.location
  sku                 = "Basic"
  admin_enabled       = true
  tags                = local.tags
}

resource "azurerm_kubernetes_cluster" "aks" {
  name                = "aks-jvm-offer-stream-hub"
  resource_group_name = azurerm_resource_group.rg.name
  location            = var.location
  dns_prefix          = "jvmoffer${local.sfx}"
  sku_tier            = "Free"
  tags                = local.tags

  default_node_pool {
    name            = "default"
    node_count      = 1
    vm_size         = var.aks_vm_size
    os_disk_size_gb = 30
  }
  identity {
    type = "SystemAssigned"
  }
  network_profile {
    network_plugin    = "kubenet"
    load_balancer_sku = "standard"
  }
}

# The cluster's outbound IP is the only address allowed through the data service firewalls.
data "azurerm_public_ip" "aks_out" {
  name                = split("/", tolist(azurerm_kubernetes_cluster.aks.network_profile[0].load_balancer_profile[0].effective_outbound_ips)[0])[8]
  resource_group_name = azurerm_kubernetes_cluster.aks.node_resource_group
}

# ---------- Event Hubs (Kafka endpoint) ----------
resource "azurerm_eventhub_namespace" "evh" {
  name                = "evh-jvm-offer-${local.sfx}"
  resource_group_name = azurerm_resource_group.rg.name
  location            = var.location
  sku                 = "Standard"
  capacity            = 1
  tags                = local.tags
}

resource "azurerm_eventhub" "topic" {
  for_each          = toset(["offers.updated", "orders.created"])
  name              = each.key
  namespace_id      = azurerm_eventhub_namespace.evh.id
  partition_count   = 3
  message_retention = 1
}

resource "azurerm_eventhub_consumer_group" "ingest" {
  name                = "offer-ingest"
  namespace_name      = azurerm_eventhub_namespace.evh.name
  eventhub_name       = azurerm_eventhub.topic["offers.updated"].name
  resource_group_name = azurerm_resource_group.rg.name
}

# ---------- PostgreSQL Flexible Server ----------
resource "azurerm_postgresql_flexible_server" "pg" {
  name                          = "psql-jvm-offer-${local.sfx}"
  resource_group_name           = azurerm_resource_group.rg.name
  location                      = var.location
  version                       = "16"
  administrator_login           = "offeradmin"
  administrator_password        = random_password.pg.result
  sku_name                      = "B_Standard_B1ms"
  storage_mb                    = 32768
  backup_retention_days         = 7
  geo_redundant_backup_enabled  = false
  public_network_access_enabled = true
  tags                          = local.tags

  lifecycle {
    ignore_changes = [zone]
  }
}

resource "azurerm_postgresql_flexible_server_database" "offers" {
  name      = "offers"
  server_id = azurerm_postgresql_flexible_server.pg.id
  charset   = "UTF8"
  collation = "en_US.utf8"
}

resource "azurerm_postgresql_flexible_server_firewall_rule" "aks" {
  name             = "aks-outbound"
  server_id        = azurerm_postgresql_flexible_server.pg.id
  start_ip_address = data.azurerm_public_ip.aks_out.ip_address
  end_ip_address   = data.azurerm_public_ip.aks_out.ip_address
}

# ---------- Cosmos DB (MongoDB API, serverless) ----------
resource "azurerm_cosmosdb_account" "cosmos" {
  name                 = "cosmos-jvm-offer-${local.sfx}"
  resource_group_name  = azurerm_resource_group.rg.name
  location             = var.location
  offer_type           = "Standard"
  kind                 = "MongoDB"
  mongo_server_version = "7.0"
  ip_range_filter      = [data.azurerm_public_ip.aks_out.ip_address]
  tags                 = local.tags

  capabilities {
    name = "EnableMongo"
  }
  capabilities {
    name = "EnableServerless"
  }
  consistency_policy {
    consistency_level = "Session"
  }
  geo_location {
    location          = var.location
    failover_priority = 0
  }
  backup {
    type = "Periodic"
  }
}

resource "azurerm_cosmosdb_mongo_database" "offers" {
  name                = "offers"
  resource_group_name = azurerm_resource_group.rg.name
  account_name        = azurerm_cosmosdb_account.cosmos.name
}

resource "azurerm_cosmosdb_mongo_collection" "history" {
  name                = "offer_history"
  resource_group_name = azurerm_resource_group.rg.name
  account_name        = azurerm_cosmosdb_account.cosmos.name
  database_name       = azurerm_cosmosdb_mongo_database.offers.name
  index {
    keys   = ["_id"]
    unique = true
  }
}

# ---------- Redis ----------
resource "azurerm_redis_cache" "redis" {
  name                 = "redis-jvm-offer-${local.sfx}"
  resource_group_name  = azurerm_resource_group.rg.name
  location             = var.location
  capacity             = 0
  family               = "C"
  sku_name             = "Basic"
  non_ssl_port_enabled = false
  minimum_tls_version  = "1.2"
  tags                 = local.tags
}

resource "azurerm_redis_firewall_rule" "aks" {
  name                = "aks_outbound"
  redis_cache_name    = azurerm_redis_cache.redis.name
  resource_group_name = azurerm_resource_group.rg.name
  start_ip            = data.azurerm_public_ip.aks_out.ip_address
  end_ip              = data.azurerm_public_ip.aks_out.ip_address
}

# ---------- Key Vault: holds the connection secrets that deploy.sh turns into a Kubernetes Secret ----------
resource "azurerm_key_vault" "kv" {
  name                       = "kv-offer-${local.sfx}"
  resource_group_name        = azurerm_resource_group.rg.name
  location                   = var.location
  tenant_id                  = data.azurerm_client_config.current.tenant_id
  sku_name                   = "standard"
  soft_delete_retention_days = 7
  purge_protection_enabled   = false
  tags                       = local.tags

  access_policy {
    tenant_id          = data.azurerm_client_config.current.tenant_id
    object_id          = data.azurerm_client_config.current.object_id
    secret_permissions = ["Get", "List", "Set", "Delete", "Purge", "Recover"]
  }
}

locals {
  pg_host = azurerm_postgresql_flexible_server.pg.fqdn
  secrets = {
    "kafka-jaas"        = "org.apache.kafka.common.security.plain.PlainLoginModule required username=\"$ConnectionString\" password=\"${azurerm_eventhub_namespace.evh.default_primary_connection_string}\";"
    "postgres-url"      = "jdbc:postgresql://${local.pg_host}:5432/offers?sslmode=require"
    "postgres-user"     = "offeradmin"
    "postgres-password" = random_password.pg.result
    "postgres-psql-url" = "postgresql://offeradmin:${random_password.pg.result}@${local.pg_host}:5432/offers?sslmode=require"
    "mongo-uri"         = azurerm_cosmosdb_account.cosmos.primary_mongodb_connection_string
    "redis-password"    = azurerm_redis_cache.redis.primary_access_key
  }
}

resource "azurerm_key_vault_secret" "s" {
  for_each     = nonsensitive(toset(keys(local.secrets)))
  name         = each.key
  value        = local.secrets[each.key]
  key_vault_id = azurerm_key_vault.kv.id
  tags         = local.tags
}
