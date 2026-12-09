terraform {
  required_version = ">= 1.6"

  required_providers {
    proxmox = {
      source  = "bpg/proxmox"
      version = "0.112.0"
    }
  }
}

provider "proxmox" {
  endpoint  = var.proxmox_endpoint
  api_token = var.proxmox_api_token
  username  = "terraform"
  insecure  = true
}

locals {
  ssh_public_keys = [
    trimspace(file("${path.module}/../../../configs/ssh/vcorp-auditor.pub")),
    trimspace(file("${path.module}/../../../configs/ssh/vcorp_sysadmin.pub")),
  ]
}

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
