# Contenidor LXC dns01 (BIND9). Mateix projecte, proveidor, variables i estat que kea01.
resource "proxmox_virtual_environment_container" "dns01" {
  node_name     = var.node_name
  vm_id         = var.dns01.vm_id
  description   = "Servidor DNS BIND9 de VirtualCorp (gestionat per Terraform)"
  unprivileged  = true
  start_on_boot = true
  started       = true

  initialization {
    hostname = var.dns01.hostname

    dns {
      servers = ["8.8.8.8"]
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

  cpu {
    cores = var.dns01.cores
  }

  memory {
    dedicated = var.dns01.memory_mb
  }

  disk {
    datastore_id = var.dns01.datastore
    size         = var.dns01.disk_gb
  }

  network_interface {
    name        = "eth0"
    bridge      = var.dns01.bridge
    mac_address = var.dns01.mac_address
  }

  operating_system {
    template_file_id = var.template_file_id
    type             = "debian"
  }

  features {
    nesting = true
  }
}
