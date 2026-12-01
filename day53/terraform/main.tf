terraform {
  required_version = "= 1.16.2"
  required_providers {
    azurerm = { source = "hashicorp/azurerm", version = "= 5.4.0" }
  }
}
provider "azurerm" {
  features {}
  subscription_id = var.subscription_id
  tenant_id = var.tenant_id
  resource_provider_registrations = "none"
}
variable "subscription_id" { type = string }
variable "tenant_id" { type = string }
variable "run_id" { type = string }
variable "region" { type = string }
variable "admin_password" {
  type = string
  sensitive = true
}
variable "app_password" {
  type = string
  sensitive = true
}
variable "web_password" {
  type = string
  sensitive = true
}
locals { tags = { labRun = var.run_id, Owner = "CloudSecurityLab", Purpose = "Day53 CourseDesk temporary app" } }
resource "azurerm_resource_group" "lab" {
  name = "rg-csl-app-${var.run_id}"
  location = var.region
  tags = local.tags
}
resource "azurerm_service_plan" "web" {
  name = "plan-csl-${var.run_id}"
  resource_group_name = azurerm_resource_group.lab.name
  location = azurerm_resource_group.lab.location
  os_type = "Linux"
  sku_name = "B1"
  tags = local.tags
}
resource "azurerm_mssql_server" "sql" {
  name = "sql-csl-${var.run_id}"
  resource_group_name = azurerm_resource_group.lab.name
  location = azurerm_resource_group.lab.location
  version = "12.0"
  administrator_login = "cslbootstrap"
  administrator_login_password = var.admin_password
  minimum_tls_version = "1.2"
  public_network_access_enabled = true
  tags = local.tags
}
resource "azurerm_mssql_database" "courses" {
  name = "courses"
  server_id = azurerm_mssql_server.sql.id
  sku_name = "Basic"
  max_size_gb = 2
  zone_redundant = false
  geo_backup_enabled = false
  storage_account_type = "Local"
  tags = local.tags
}
resource "azurerm_linux_web_app" "web" {
  name = "app-csl-${var.run_id}"
  resource_group_name = azurerm_resource_group.lab.name
  location = azurerm_resource_group.lab.location
  service_plan_id = azurerm_service_plan.web.id
  https_only = true
  ftp_publish_basic_authentication_enabled = false
  webdeploy_publish_basic_authentication_enabled = false
  site_config {
    always_on = true
    minimum_tls_version = "1.2"
    ftps_state = "Disabled"
    application_stack { dotnet_version = "10.0" }
  }
  app_settings = {
    Sql__Server = azurerm_mssql_server.sql.fully_qualified_domain_name
    Sql__Database = azurerm_mssql_database.courses.name
    Sql__Password = var.app_password
    Lab__Password = var.web_password
    ASPNETCORE_FORWARDEDHEADERS_ENABLED = "true"
    Logging__LogLevel__Default = "Information"
    Logging__LogLevel__Microsoft_AspNetCore = "Warning"
  }
  tags = local.tags
}
