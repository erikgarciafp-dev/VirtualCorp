locals {
  # Serveis LXC gestionats per Terraform; la MAC surt del recurs Proxmox, no s'escriu a ma.
  # dns01 va per DHCP: sense vcorp_ipv4_cidr ni ansible_host (la IP la dona la reserva Kea).
  terraform_services = {
    kea01 = {
      hostname          = var.kea01.hostname
      vcorp_mac_address = proxmox_virtual_environment_container.kea01.network_interface[0].mac_address
      vcorp_network     = "privada"
      vcorp_ipv4_cidr   = var.kea01.address
      ansible_host      = split("/", var.kea01.address)[0]
    }
    dns01 = {
      hostname          = var.dns01.hostname
      vcorp_mac_address = proxmox_virtual_environment_container.dns01.network_interface[0].mac_address
      vcorp_network     = "privada"
    }
  }

  ansible_inventory = {
    all = {
      children = {
        proxmox_lxc = {
          children = {
            terraform_services = {
              hosts = local.terraform_services
            }
          }
        }
        kea_dhcp = {
          hosts = { kea01 = {} }
        }
        bind_dns = {
          hosts = { dns01 = {} }
        }
      }
    }
  }
}

resource "local_file" "ansible_inventory" {
  filename        = "${path.module}/../../../automation/ansible/inventories/proxmox_lxc.yml"
  content         = yamlencode(local.ansible_inventory)
  file_permission = "0644"
}
