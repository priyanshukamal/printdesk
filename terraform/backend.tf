# State location (document this in the README / evidence):
#   DEFAULT: local state in terraform/terraform.tfstate on the operator's
#   Ubuntu machine. It is git-ignored. Back it up privately; never commit it.
#
# OPTIONAL: only if the trainer supplies a state Storage Account and grants your
# user "Storage Blob Data Contributor" on it, uncomment the block below, fill
# the placeholders and run:  terraform init -migrate-state
# Do not create that storage account or any role assignment yourself.
#
# terraform {
#   backend "azurerm" {
#     resource_group_name  = "<TRAINER_STATE_RESOURCE_GROUP>"
#     storage_account_name = "<TRAINER_STATE_STORAGE_ACCOUNT>"
#     container_name       = "<TRAINER_STATE_CONTAINER>"
#     key                  = "printdesk-<TEAM_NAME>.tfstate"
#     use_azuread_auth     = true
#   }
# }
