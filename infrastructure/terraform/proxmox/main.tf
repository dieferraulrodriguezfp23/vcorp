terraform {
  required_version = ">= 1.6"

  required_providers {
    proxmox = {
      source  = "bpg/proxmox"
      version = "0.112.0"
    }
    local = {
      source  = "hashicorp/local"
      version = "~> 2.5"
    }
  }
}

# Terraform crea los contenedores y deja a Ansible un inventario con sus MAC.
provider "proxmox" {
  endpoint  = var.proxmox_endpoint
  api_token = var.proxmox_api_token
  username  = "terraform"
  insecure  = true
}

locals {
  # claves autorizadas dentro de los dos contenedores
  ssh_public_keys = [
    trimspace(file("${path.module}/../../../configs/ssh/vcorp-auditor.pub")),
    trimspace(file("${path.module}/../../../configs/ssh/vcorp_sysadmin.pub")),
  ]

  # dhcp01 tiene IP fija; dns01 pide IP por DHCP con una MAC reservada en Kea.
  terraform_services = {
    dhcp01 = {
      hostname          = "dhcp01"
      vcorp_mac_address = proxmox_virtual_environment_container.dhcp01.network_interface[0].mac_address
      vcorp_network     = "privada"
      vcorp_ipv4_cidr   = var.dhcp01_ip
      ansible_host      = split("/", var.dhcp01_ip)[0]
    }
    dns01 = {
      hostname          = "dns01"
      vcorp_mac_address = proxmox_virtual_environment_container.dns01.network_interface[0].mac_address
      vcorp_network     = "privada"
    }
  }

  # Inventario que consume Ansible después del apply.
  ansible_inventory = {
    all = {
      children = {
        proxmox_lxc = {
          children = {
            terraform_services = {
              hosts = local.terraform_services
            }
            kea_dhcp = {
              hosts = {
                dhcp01 = {}
              }
            }
            bind_dns = {
              hosts = {
                dns01 = {}
              }
            }
          }
        }
      }
    }
  }
}

# Servidor Kea DHCPv4 de la delegación.
resource "proxmox_virtual_environment_container" "dhcp01" {
  node_name      = var.proxmox_node
  vm_id          = var.dhcp01_vm_id
  unprivileged   = true
  started        = true
  start_on_boot  = true
  protection     = false
  timeout_create = 1800
  description    = "Kea DHCP server per a la delegacio 22"

  cpu {
    cores = 1
  }

  memory {
    dedicated = 512
    swap      = 0
  }

  disk {
    datastore_id = var.dhcp01_datastore
    size         = 6
  }

  initialization {
    hostname = var.dhcp01_hostname

    dns {
      domain  = "virtualcorp.local"
      servers = var.dhcp01_dns
    }

    ip_config {
      ipv4 {
        address = var.dhcp01_ip
        gateway = var.dhcp01_gateway
      }
    }

    user_account {
      keys = local.ssh_public_keys
    }
  }

  network_interface {
    name   = "eth0"
    bridge = var.dhcp01_bridge
  }

  operating_system {
    template_file_id = var.lxc_template
    type             = "debian"
  }

  lifecycle {
    ignore_changes = [operating_system[0].template_file_id, features]
  }
}


# Servidor BIND9. La MAC fija permite que Kea le entregue siempre 10.22.0.137.
resource "proxmox_virtual_environment_container" "dns01" {
  node_name      = var.proxmox_node
  vm_id          = var.dns01_vm_id
  unprivileged   = true
  started        = true
  start_on_boot  = true
  protection     = false
  timeout_create = 1800
  description    = "BIND9 DNS server per a la delegacio 22"

  cpu {
    cores = 1
  }

  memory {
    dedicated = 512
    swap      = 0
  }

  disk {
    datastore_id = var.dns01_datastore
    size         = 6
  }

  initialization {
    hostname = var.dns01_hostname

    dns {
      domain  = "dieferraulrodriguezfp23.lan"
      servers = var.dns01_dns
    }

    ip_config {
      ipv4 {
        address = "dhcp"
      }
    }

    user_account {
      keys = local.ssh_public_keys
    }
  }

  network_interface {
    name        = "eth0"
    bridge      = var.dhcp01_bridge
    mac_address = var.dns01_mac
  }

  operating_system {
    template_file_id = var.lxc_template
    type             = "debian"
  }

  lifecycle {
    ignore_changes = [operating_system[0].template_file_id, features]
  }
}

# Este fichero lo ignora Git: se regenera en cada apply.
resource "local_file" "ansible_inventory" {
  filename        = "${path.module}/../../../automation/ansible/inventories/proxmox_lxc.yml"
  content         = yamlencode(local.ansible_inventory)
  file_permission = "0644"

  depends_on = [
    proxmox_virtual_environment_container.dhcp01,
    proxmox_virtual_environment_container.dns01,
  ]
}
