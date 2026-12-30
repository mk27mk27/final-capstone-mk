variable "subscription_id" {
  description = "Trainer-approved Azure subscription ID."
  type        = string
}

variable "resource_group_name" {
  description = "Existing lab resource group. Terraform does not create or delete it."
  type        = string
  default     = "RG-Birlasoft17"
  validation {
    condition     = lower(var.resource_group_name) == "rg-birlasoft17"
    error_message = "RoomWise must use the existing lab resource group RG-Birlasoft17."
  }
}

variable "location" {
  description = "RoomWise resources are restricted to Central India."
  type        = string
  default     = "centralindia"
  validation {
    condition     = lower(var.location) == "centralindia"
    error_message = "RoomWise resources must be deployed only in Central India (centralindia)."
  }
}

variable "naming_prefix" {
  description = "Naming prefix used for RoomWise Azure resources."
  type        = string
  default     = "roomwise-birlasoft17"
  validation {
    condition     = can(regex("^[a-z0-9-]{3,30}$", var.naming_prefix))
    error_message = "naming_prefix must contain 3-30 lowercase letters, digits or hyphens."
  }
}

variable "vnet_name" {
  description = "RoomWise virtual network name."
  type        = string
  default     = "roomwise-birlasoft17-vnet"
}

variable "vnet_address_space" {
  description = "Address space based on the reviewed RoomWise reference design."
  type        = list(string)
  default     = ["10.10.0.0/16"]
  validation {
    condition     = length(var.vnet_address_space) > 0 && alltrue([for cidr in var.vnet_address_space : can(cidrhost(cidr, 0))])
    error_message = "vnet_address_space must contain valid CIDR ranges."
  }
}

variable "subnet_name" {
  description = "RoomWise application subnet name."
  type        = string
  default     = "roomwise-birlasoft17-subnet"
}

variable "subnet_address_prefix" {
  description = "Application subnet based on the reviewed RoomWise reference design."
  type        = string
  default     = "10.10.1.0/24"
  validation {
    condition     = can(cidrhost(var.subnet_address_prefix, 0))
    error_message = "subnet_address_prefix must be a valid CIDR."
  }
}

variable "nsg_name" {
  description = "RoomWise network security group name."
  type        = string
  default     = "roomwise-birlasoft17-nsg"
}

variable "nic_name" {
  description = "RoomWise network interface name."
  type        = string
  default     = "roomwise-birlasoft17-nic"
}

variable "public_ip_name" {
  description = "RoomWise standard static public IP resource name."
  type        = string
  default     = "roomwise-birlasoft17-pip"
}

variable "vm_name" {
  description = "RoomWise Linux VM resource name."
  type        = string
  default     = "roomwise-birlasoft17-vm"
}

variable "vm_size" {
  description = "RoomWise VM SKU required for this deployment; verify Central India availability and subscription quota before apply."
  type        = string
  default     = "Standard_B2ls_v2"
}

variable "os_disk_type" {
  description = "Managed OS disk SKU based on the reference Terraform design."
  type        = string
  default     = "StandardSSD_LRS"
}

variable "os_disk_size_gb" {
  description = "Managed OS disk size."
  type        = number
  default     = 64
  validation {
    condition     = var.os_disk_size_gb >= 30 && var.os_disk_size_gb <= 1024
    error_message = "os_disk_size_gb must be between 30 and 1024 GB."
  }
}

variable "admin_username" {
  description = "Linux administrator username. Password authentication is disabled."
  type        = string
  default     = "azureuser"
}

variable "ssh_public_key_path" {
  description = "Path to the SSH public key on the private Terraform control VM."
  type        = string
  default     = "~/.ssh/RoomWise.pub"
}

variable "ssh_allowed_cidr" {
  description = "Your approved public source IP/CIDR permitted for SSH. Replace the placeholder with your own address."
  type        = string
  validation {
    condition     = can(cidrhost(var.ssh_allowed_cidr, 0))
    error_message = "ssh_allowed_cidr must be a valid CIDR range."
  }
}

variable "vm_managed_identity_name" {
  description = "Name of the RoomWise user-assigned managed identity created by Terraform."
  type        = string
  default     = "roomwise-birlasoft17-uami"
}

variable "tags" {
  description = "Tags applied to RoomWise resources."
  type        = map(string)
  default = {
    project     = "roomwise"
    environment = "capstone"
    team        = "birlasoft17"
    managed_by  = "terraform"
  }
}