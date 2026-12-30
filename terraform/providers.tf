provider "azurerm" {
  features {}

  subscription_id = var.subscription_id

  # Students hold Workload-RG scope only, so Terraform must not try to
  # register resource providers on the subscription.
  resource_provider_registrations = "none"
}
