variable "subscription_id" {
  type        = string
  description = "Trainer-supplied Azure subscription ID."
  validation {
    condition     = can(regex("^[0-9a-fA-F-]{36}$", var.subscription_id))
    error_message = "subscription_id must be a GUID; replace the placeholder."
  }
}

variable "resource_group_name" {
  type        = string
  description = "Existing team Workload resource group (not created by Terraform)."
}

variable "location" {
  type        = string
  description = "Trainer-approved Azure region, e.g. centralindia."
}

variable "name_prefix" {
  type        = string
  description = "Prefix for all resource names, following the trainer naming rule."
  default     = "printdesk"
  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{1,30}$", var.name_prefix))
    error_message = "Use 2-31 lowercase letters, digits or hyphens."
  }
}

variable "vm_size" {
  type        = string
  description = "Trainer-approved x86_64 VM SKU."
}

variable "admin_username" {
  type        = string
  description = "Linux administrator user name."
  default     = "azureuser"
}

variable "ssh_public_key_path" {
  type        = string
  description = "Path to the team RSA public key file."
  default     = "~/.ssh/printdesk_rsa.pub"
}

variable "ssh_source_cidr" {
  type        = string
  description = "Approved team public IP/CIDR allowed to SSH, e.g. 203.0.113.10/32."
  validation {
    condition = (
      can(cidrhost(var.ssh_source_cidr, 0)) &&
      try(tonumber(split("/", var.ssh_source_cidr)[1]) >= 24, false)
    )
    error_message = "ssh_source_cidr must be an IPv4 CIDR of /24 or narrower (never 0.0.0.0/0)."
  }
}

variable "runtime_identity_id" {
  type        = string
  description = "Full resource ID of the trainer-supplied VM Runtime user-assigned managed identity."
  validation {
    condition     = var.runtime_identity_id == "" || can(regex("(?i)^/subscriptions/[^/]+/resourceGroups/[^/]+/providers/Microsoft.ManagedIdentity/userAssignedIdentities/[^/]+$", var.runtime_identity_id))
    error_message = "Provide the full user-assigned managed identity resource ID."
  }
}

variable "vnet_address_space" {
  type    = string
  default = "10.20.0.0/16"
}

variable "subnet_address_prefix" {
  type    = string
  default = "10.20.1.0/24"
}

variable "os_disk_type" {
  type    = string
  default = "StandardSSD_LRS"
}

variable "os_disk_size_gb" {
  type    = number
  default = 30
}

variable "tags" {
  type        = map(string)
  description = "Trainer-approved tags applied to every resource."
}
