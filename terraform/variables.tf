variable "subscription_id" {
  description = "Trainer-approved Azure subscription ID."
  type        = string
}
variable "resource_group_name" {
  description = "Existing trainer-assigned resource group. Terraform does not create or delete it."
  type        = string
}
variable "location" {
  description = "Approved Azure region. Null uses the location of the assigned resource group."
  type        = string
  default     = null
  nullable    = true
}
variable "vnet_name" {
  description = "Approved unique name for the RoomWise virtual network."
  type        = string
  default     = "vnet-roomwise-dev"
}
variable "vnet_address_space" {
  description = "Trainer-approved unused VNet CIDR range. Do not copy an address range from another project."
  type        = list(string)
}
variable "subnet_name" {
  description = "RoomWise application subnet name."
  type        = string
  default     = "snet-roomwise-app"
}
variable "subnet_address_prefix" {
  description = "Trainer-approved subnet CIDR contained within the VNet range."
  type        = string
}
variable "nsg_name" {
  description = "RoomWise network security group name."
  type        = string
  default     = "nsg-roomwise-dev"
}
variable "nic_name" {
  description = "RoomWise network interface name."
  type        = string
  default     = "nic-roomwise-dev"
}
variable "public_ip_name" {
  description = "RoomWise standard static public IP resource name."
  type        = string
  default     = "pip-roomwise-dev"
}
variable "vm_name" {
  description = "RoomWise Linux VM name."
  type        = string
  default     = "vm-roomwise-dev-01"
}
variable "vm_size" {
  description = "VM SKU explicitly approved for this assignment and region."
  type        = string
}
variable "os_disk_type" {
  description = "Approved managed OS disk SKU."
  type        = string
  default     = "StandardSSD_LRS"
}
variable "admin_username" {
  description = "Linux administrator name. Password authentication is disabled."
  type        = string
  default     = "roomwiseadmin"
}
variable "admin_ssh_public_key" {
  description = "Contents of the public SSH key. Never provide the private key."
  type        = string
  sensitive   = true
}
variable "ssh_allowed_cidr" {
  description = "Trainer-approved source CIDR for SSH. Use the narrowest approved range; never use 0.0.0.0/0."
  type        = string
  validation {
    condition     = can(cidrhost(var.ssh_allowed_cidr, 0))
    error_message = "ssh_allowed_cidr must be a valid CIDR range."
  }
}
variable "vm_managed_identity_id" {
  description = "Resource ID of the trainer-provided user-assigned managed identity to attach to the VM."
  type        = string
  validation {
    condition     = startswith(lower(var.vm_managed_identity_id), "/subscriptions/")
    error_message = "Provide the full resource ID of the trainer-provided user-assigned managed identity."
  }
}
variable "tags" {
  description = "Approved resource tags."
  type        = map(string)
  default = {
    Application = "RoomWise"
    Environment = "Training"
    ManagedBy   = "Terraform"
  }
}
