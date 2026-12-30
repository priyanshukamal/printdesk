output "vm_resource_id" {
  description = "Send this exact value to the trainer for stage-2 pipeline authorization."
  value       = azurerm_linux_virtual_machine.vm.id
}

output "vm_name" {
  description = "Set as GitHub repository variable AZURE_VM_NAME."
  value       = azurerm_linux_virtual_machine.vm.name
}

output "resource_group_name" {
  description = "Set as GitHub repository variable AZURE_RESOURCE_GROUP."
  value       = data.azurerm_resource_group.workload.name
}

output "public_ip_address" {
  value = azurerm_public_ip.vm.ip_address
}

output "nsg_name" {
  value = azurerm_network_security_group.web.name
}

output "ssh_tunnel_command" {
  value = "ssh -N -i ~/.ssh/printdesk_rsa -L 127.0.0.1:8080:127.0.0.1:80 -L 127.0.0.1:3000:127.0.0.1:3000 -L 127.0.0.1:9090:127.0.0.1:9090 ${var.admin_username}@${azurerm_public_ip.vm.ip_address}"
}
