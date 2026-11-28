# Terraform: contenidor LXC `kea01` a Proxmox

Crea el contenidor `kea01` (servidor DHCP Kea) a `pve01` amb el provider `bpg/proxmox` (sèrie 0.112.x).

## Requisits

- Terraform >= 1.6 al node de control.
- Túnel WireGuard actiu: `pve01` (10.7.0.133) només s'hi arriba per la VPN.
- Plantilla Debian 13 `amd64`, rol, usuari i token de Terraform: `infrastructure/bash/prepare_terraform_proxmox.sh`.
- NIC de `pve01` amb `--nicpromisc1 allow-all` (ja ho fa `deploy_pve01.sh`); sense això els contenidors no reben tràfic unicast a VirtualBox.

## Credencials

El script escriu `proxmox_endpoint`, `proxmox_token_id` i `proxmox_token_secret` a `terraform.local.tfvars` (mode 0600, ignorat per Git). No hi ha cap token ni contrasenya als `.tf` ni al repositori.

## Ús

    cd infrastructure/terraform/proxmox
    terraform init
    terraform fmt -check
    terraform validate
    terraform plan -var-file=terraform.local.tfvars
    terraform apply -var-file=terraform.local.tfvars

`-var-file` és necessari perquè el nom `terraform.local.tfvars` no es carrega automàticament.

## Paràmetres de `kea01`

Definits a la variable `kea01` de `variables.tf`: ID 201, hostname `kea01`, IP 10.7.0.136/26, gateway 10.7.0.129, DNS 8.8.8.8, bridge `vmbr0` (xarxa privada), plantilla `local:vztmpl/debian-13-standard_13.6-1_amd64.tar.zst`, 1 nucli, 512 MB de RAM i 6 GB de disc a `local-lvm`. Contenidor sense privilegis, amb arrencada automàtica i les claus SSH de `vcorp_auditor` i `sysadmin`.

## Verificació

Després de l'`apply`, `terraform plan` ha de dir `No changes` i `ssh -i ~/.ssh/vcorp_sysadmin root@10.7.0.136` ha d'entrar.

## Git

Es versiona `.terraform.lock.hcl`. S'ignoren `.terraform/`, `terraform.tfstate*` i `terraform.local.tfvars`.

## Contenidor dns01 (activitat DNS)

- Recurs `proxmox_virtual_environment_container.dns01` (`dns01.tf`) al mateix projecte, proveidor, variables i estat que `kea01`.
- LXC 202, Debian 13, bridge `privada`, IPv4 per DHCP: no te adreca ni gateway estatics.
- MAC fixa i local `02:00:00:00:00:89`. L'ultim byte es `0x89 = 8*16 + 9 = 137`, el mateix que l'ultim octet de la IP reservada `10.7.0.137`. El primer byte `02` marca una adreca administrada localment, i no coincideix amb cap MAC real (VirtualBox fa servir `08:00:27`).
- La MAC es defineix a la variable `dns01` i es llegeix del recurs de Proxmox per generar l'inventari.

## Inventari d'Ansible generat

- `inventory.tf` genera `automation/ansible/inventories/proxmox_lxc.yml` amb `yamlencode` i `hashicorp/local` (`local_file`).
- Grups: `terraform_services`, `kea_dhcp` i `bind_dns`.
- Nomes els hosts amb IP estatica (`kea01`) porten `vcorp_ipv4_cidr` i `ansible_host`. `dns01` no, perque la seva IP la dona DHCP; es guarda a la llista `terraform_service_ip_assignments` (`group_vars/all/services.yml`).
- Es un fitxer local: esta a `.gitignore` i no s'edita a ma, es regenera amb `terraform apply`.
- `.terraform.lock.hcl` si es versiona, per fixar les versions dels proveidors.

## Us

- Flux manual: `terraform fmt -recursive`, `validate`, `plan`, `apply`, i despres `ansible-inventory --graph` i `--host dns01`.
- Desplegament complet: `make deploy_dns` (Terraform, Kea, renovacio del lease de dns01 i BIND).
- El token de Proxmox nomes es a `terraform.local.tfvars` (mode 600, fora de Git).
