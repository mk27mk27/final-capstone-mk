output "vm_name" {
  description = "Provisioned RoomWise VM name."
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
output "vm_private_ip" {
  description = "Private address of the RoomWise VM."
  value       = azurerm_network_interface.roomwise.private_ip_address
}
output "vm_admin_username" {
  description = "Linux administrator username."
  value       = var.admin_username
}
output "ssh_command" {
  description = "Replace the key path with the private key on the SSH client."
  value       = "ssh -i ~/.ssh/roomwise_vm ${var.admin_username}@${azurerm_public_ip.roomwise.ip_address}"
}
