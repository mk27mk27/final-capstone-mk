data "azurerm_resource_group" "assigned" {
  name = var.resource_group_name
}

locals {
  location = var.location
  tags     = merge(var.tags, { Project = "RoomWise" })
}

resource "azurerm_user_assigned_identity" "roomwise_vm" {
  name                = var.vm_managed_identity_name
  resource_group_name = data.azurerm_resource_group.assigned.name
  location            = local.location
  tags                = local.tags
}

resource "azurerm_virtual_network" "roomwise" {
  name                = var.vnet_name
  address_space       = var.vnet_address_space
  location            = local.location
  resource_group_name = data.azurerm_resource_group.assigned.name
  tags                = local.tags
}

resource "azurerm_subnet" "roomwise" {
  name                 = var.subnet_name
  resource_group_name  = data.azurerm_resource_group.assigned.name
  virtual_network_name = azurerm_virtual_network.roomwise.name
  address_prefixes     = [var.subnet_address_prefix]
}

resource "azurerm_network_security_group" "roomwise" {
  name                = var.nsg_name
  location            = local.location
  resource_group_name = data.azurerm_resource_group.assigned.name
  tags                = local.tags

  security_rule {
    name                       = "AllowApprovedSshInbound"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "22"
    source_address_prefix      = var.ssh_allowed_cidr
    destination_address_prefix = "*"
  }
}

resource "azurerm_subnet_network_security_group_association" "roomwise" {
  subnet_id                 = azurerm_subnet.roomwise.id
  network_security_group_id = azurerm_network_security_group.roomwise.id
}

resource "azurerm_public_ip" "roomwise" {
  name                = var.public_ip_name
  location            = local.location
  resource_group_name = data.azurerm_resource_group.assigned.name
  allocation_method   = "Static"
  sku                 = "Standard"
  sku_tier            = "Regional"
  ip_version          = "IPv4"
  tags                = local.tags
}

resource "azurerm_network_interface" "roomwise" {
  name                = var.nic_name
  location            = local.location
  resource_group_name = data.azurerm_resource_group.assigned.name
  tags                = local.tags

  ip_configuration {
    name                          = "primary"
    subnet_id                     = azurerm_subnet.roomwise.id
    private_ip_address_allocation = "Dynamic"
    public_ip_address_id          = azurerm_public_ip.roomwise.id
  }
}

resource "azurerm_linux_virtual_machine" "roomwise" {
  name                            = var.vm_name
  computer_name                   = "roomwise-vm"
  resource_group_name             = data.azurerm_resource_group.assigned.name
  location                        = local.location
  size                            = var.vm_size
  admin_username                  = var.admin_username
  disable_password_authentication = true
  network_interface_ids           = [azurerm_network_interface.roomwise.id]
  tags                            = local.tags

  admin_ssh_key {
    username   = var.admin_username
    public_key = file(pathexpand(var.ssh_public_key_path))
  }

  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.roomwise_vm.id]
  }

  os_disk {
    name                 = "${var.naming_prefix}-osdisk"
    caching              = "ReadWrite"
    storage_account_type = var.os_disk_type
    disk_size_gb         = var.os_disk_size_gb
  }

  source_image_reference {
    publisher = "Canonical"
    offer     = "0001-com-ubuntu-server-jammy"
    sku       = "22_04-lts-gen2"
    version   = "latest"
  }

  boot_diagnostics {}
}