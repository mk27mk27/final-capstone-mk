output "resource_group_name" {
  description = "Existing lab resource group used by RoomWise."
  value       = data.azurerm_resource_group.assigned.name
}

output "resource_group_id" {
  description = "Existing lab resource group resource ID."
  value       = data.azurerm_resource_group.assigned.id
}

output "virtual_network_id" {
  description = "RoomWise virtual network resource ID."
  value       = azurerm_virtual_network.roomwise.id
}

output "subnet_id" {
  description = "RoomWise subnet resource ID."
  value       = azurerm_subnet.roomwise.id
}

output "nsg_name" {
  description = "RoomWise network security group name."
  value       = azurerm_network_security_group.roomwise.name
}

output "nsg_id" {
  description = "RoomWise network security group resource ID."
  value       = azurerm_network_security_group.roomwise.id
}

output "vm_name" {
  description = "RoomWise Linux VM name."
  value       = azurerm_linux_virtual_machine.roomwise.name
}

output "vm_resource_id" {
  description = "Exact VM resource ID for trainer-authorized GitHub Actions Run Command access."
  value       = azurerm_linux_virtual_machine.roomwise.id
}

output "vm_public_ip" {
  description = "Static public IP used only for restricted SSH access."
  value       = azurerm_public_ip.roomwise.ip_address
}

output "public_ip_resource_id" {
  description = "Standard static public IP resource ID."
  value       = azurerm_public_ip.roomwise.id
}

output "nic_id" {
  description = "RoomWise network interface resource ID."
  value       = azurerm_network_interface.roomwise.id
}

output "vm_admin_username" {
  description = "Linux administrator username."
  value       = var.admin_username
}

output "vm_managed_identity_resource_id" {
  description = "Resource ID of the Terraform-created user-assigned managed identity."
  value       = azurerm_user_assigned_identity.roomwise_vm.id
}

output "vm_managed_identity_client_id" {
  description = "Client ID to configure as AZURE_VM_MI_CLIENT_ID in GitHub Actions after trainer approval."
  value       = azurerm_user_assigned_identity.roomwise_vm.client_id
}

output "vm_managed_identity_principal_id" {
  description = "Principal/object ID the trainer needs when granting the identity Blob data access."
  value       = azurerm_user_assigned_identity.roomwise_vm.principal_id
}

output "ssh_command" {
  description = "SSH command for the private control VM."
  value       = "ssh -i ~/.ssh/RoomWise ${var.admin_username}@${azurerm_public_ip.roomwise.ip_address}"
}