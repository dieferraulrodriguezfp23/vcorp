#!/usr/bin/env bash

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/../equipment_common.sh"

TERRAFORM_DIR="${PROJECT_ROOT}/infrastructure/terraform/proxmox"
ANSIBLE_DIR="${PROJECT_ROOT}/automation/ansible"
TOKEN_FILE="${PROJECT_ROOT}/artifacts/terraform/api-token"
PVE01_HOST="${PVE01_IP:-10.22.0.133/26}"
PVE01_HOST="${PVE01_HOST%/*}"
ANSIBLE_PLAYBOOK="${ANSIBLE_PLAYBOOK:-$(command -v ansible-playbook 2>/dev/null || true)}"

if ! ip link show vcorp-router0 >/dev/null 2>&1; then
    log_err "La interfaz WireGuard 'vcorp-router0' no está activa."
    log_err "Actívala antes de lanzar el despliegue DNS."
    exit 1
fi

if [[ ! -f "$TOKEN_FILE" ]]; then
    log_err "Falta el token de Terraform en $TOKEN_FILE."
    exit 1
fi

if [[ -z "$ANSIBLE_PLAYBOOK" ]]; then
    log_err "No se ha encontrado ansible-playbook en PATH."
    exit 1
fi

# Terraform necesita el endpoint y el token; no se guardan en Git.
export TF_VAR_proxmox_endpoint="https://${PVE01_HOST}:8006"
export TF_VAR_proxmox_api_token="$(cat "$TOKEN_FILE")"

log_info "Inicializando Terraform"
terraform -chdir="$TERRAFORM_DIR" init

log_info "Revisando el plan de Terraform"
terraform -chdir="$TERRAFORM_DIR" plan -out=tfplan

log_info "Aplicando Terraform"
terraform -chdir="$TERRAFORM_DIR" apply tfplan

# systemd 257 necesita nesting dentro del LXC; el cambio se hace en Proxmox.
log_info "Habilitando nesting en dns01 para systemd"
ssh -i "${SYSADMIN_PRIVATE_KEY_FILE:-$HOME/.ssh/vcorp_sysadmin}" \
    -o StrictHostKeyChecking=no \
    -o UserKnownHostsFile=/dev/null \
    -o ConnectTimeout=10 \
    "root@${PVE01_HOST}" \
    "pct set 202 --features nesting=1 && pct reboot 202"

log_info "Esperando a que dns01 vuelva a responder"
wait_ssh_key 10.22.0.137 22 "${SYSADMIN_PRIVATE_KEY_FILE:-$HOME/.ssh/vcorp_sysadmin}" root 600

log_info "Sincronizando reservas de Kea"
cd "$ANSIBLE_DIR"
"$ANSIBLE_PLAYBOOK" playbooks/configure_dhcp_dns.yml

log_info "Aplicando la configuración de BIND9"
"$ANSIBLE_PLAYBOOK" playbooks/configure_dns.yml

log_ok "Servicio DNS desplegado"
