terraform {
  backend "azurerm" {
    resource_group_name  = "rg-enterprise-ai-tfstate"
    storage_account_name = "juniaaitfstate299637307"
    container_name       = "tfstate"
    key                  = "prod.terraform.tfstate"
    use_azuread_auth     = true
    use_cli              = true
  }
}
