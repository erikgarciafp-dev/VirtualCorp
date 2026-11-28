ifeq ($(wildcard .env),)
$(error Missing .env; create it from .env.example with: cp .env.example .env)
endif

include .env

export SYSADMIN_PASSWORD PROJECT_ROOT ARTIFACTS_DIR CONFIGS_DIR SSH_PUBLIC_KEY_DIR SSH_PRIVATE_KEY_DIR
export ISO_DIR DEBIAN_VERSION DEBIAN_ISO_FILENAME DEBIAN_ISO_URL DEBIAN_ISO_SHA256 DEBIAN_ISO_PATH
export VBOX_UNATTENDED_DIR PRESEED_DIR TEMPLATE_SERVER_NAME TEMPLATE_DESKTOP_NAME TEMPLATE_SNAPSHOT_NAME TEMPLATE_USER TEMPLATE_DOMAIN
export PROXMOX_VERSION PROXMOX_ISO_FILENAME PROXMOX_ISO_URL PROXMOX_ISO_SHA256 PROXMOX_ISO_PATH
export ROUTEROS_VERSION ROUTEROS_VDI_FILENAME ROUTEROS_VDI_PATH ROUTEROS_BOX_NAME ROUTEROS_BOX_FILE
export VBOX_ROOT_GROUP VM_ROUTERS_GROUP VM_TEMPLATES_GROUP VBOXMANAGE_BIN

BASH_DIR := $(PROJECT_ROOT)/infrastructure/bash
BOOTSTRAP_DIR := $(PROJECT_ROOT)/automation/scripts/bootstrap

.PHONY: deploy_clones delete-clones verify-clones deploy_pve01 delete-pve01 verify-pve01 deploy_equipment delete-equipment verify-equipment create_templates delete-templates help deploy-routers delete-routers reset-routers reset_routers ssh-keys routeros-box deploy_dns

help:
	@printf '%s\n' \
	  'Targets:' \
	  '  deploy-routers  Create and configure the router VMs' \
	  '  delete-routers  Delete the router VM group' \
	  '  reset-routers   Delete and redeploy the router VMs' \
	  '  ssh-keys        Generate the project SSH keys' \
	  '  routeros-box    Build the RouterOS Vagrant box'

deploy-routers:
	"$(BASH_DIR)/deploy_routers.sh"

delete-routers:
	"$(BASH_DIR)/del_vbox_group.sh" --routers

reset-routers:
	"$(BASH_DIR)/del_vbox_group.sh" --routers
	"$(BASH_DIR)/deploy_routers.sh"

# Keep the original target name available for existing callers.
reset_routers: reset-routers

ssh-keys:
	"$(BOOTSTRAP_DIR)/create_ssh_keys.sh"

routeros-box:
	"$(BOOTSTRAP_DIR)/create_mikrotik_box.sh"

create_templates:
	"$(BASH_DIR)/create_templates.sh" $(TEMPLATES)

delete-templates:
	"$(BASH_DIR)/create_templates.sh" --delete

deploy_clones:
	"$(BASH_DIR)/deploy_equipment.sh"

delete-clones:
	"$(BASH_DIR)/deploy_equipment.sh" --delete

verify-clones:
	"$(BASH_DIR)/deploy_equipment.sh" --verify

deploy_pve01:
	"$(BASH_DIR)/deploy_pve01.sh"

delete-pve01:
	"$(BASH_DIR)/deploy_pve01.sh" --delete

verify-pve01:
	"$(BASH_DIR)/deploy_pve01.sh" --verify

deploy_equipment: deploy_clones deploy_pve01

delete-equipment: delete-pve01 delete-clones

verify-equipment: verify-clones verify-pve01

deploy_dns:
	cd "$(PROJECT_ROOT)/infrastructure/terraform/proxmox" && terraform init -input=false && terraform plan -input=false -var-file=terraform.local.tfvars && terraform apply -input=false -auto-approve -var-file=terraform.local.tfvars
	cd "$(PROJECT_ROOT)/automation/ansible" && ansible-galaxy collection install -r requirements.yml
	cd "$(PROJECT_ROOT)/automation/ansible" && ansible-playbook playbooks/configure_dhcp_dns.yml --limit kea_dhcp
	"$(BASH_DIR)/renew_lxc_lease.sh" 202 $$(awk -F'\t' '$$1=="dns01"{print $$3}' "$(PROJECT_ROOT)/configs/address-plan.tsv")
	cd "$(PROJECT_ROOT)/automation/ansible" && ansible-playbook playbooks/configure_dhcp_dns.yml
