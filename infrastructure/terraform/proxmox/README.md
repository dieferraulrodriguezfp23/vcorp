# Terraform de Proxmox

Este directorio crea y mantiene los contenedores LXC de servicios en `pve01` con Terraform y el proveedor `bpg/proxmox`:

- `dhcp01`: servidor Kea DHCPv4.
- `dns01`: servidor BIND9.

También genera el inventario que usa Ansible en `automation/ansible/inventories/proxmox_lxc.yml`.

## Requisitos

- Terraform 1.6 o posterior.
- Acceso a la API de Proxmox por el túnel WireGuard.
- Token API con permisos para crear y gestionar contenedores.
- Plantilla LXC Debian 13 descargada en `local`:

```text
local:vztmpl/debian-13-standard_13.6-1_amd64.tar.zst
```

## Credenciales

El endpoint y el token se pasan por variables de entorno. No se guardan en el repositorio:

```bash
export TF_VAR_proxmox_endpoint="https://10.22.0.133:8006"
export TF_VAR_proxmox_api_token="$(cat ../../../artifacts/terraform/api-token)"
```

## Uso

```bash
terraform init
terraform fmt -recursive
terraform validate
terraform plan
terraform apply
```

Para comprobar que no hay cambios pendientes:

```bash
terraform plan
```

Debe responder `No changes`.

## Contenedores

### `dhcp01`

- ID: `201`
- IP: `10.22.0.136/26`
- Gateway: `10.22.0.129`
- Plantilla: Debian 13
- Disco: 6 GB en `local-lvm`
- RAM: 512 MB
- CPU: 1 core
- Uso: Kea DHCPv4

### `dns01`

- ID: `202`
- IP: DHCP con reserva Kea `10.22.0.137`
- MAC: `02:00:00:00:00:89`
- Gateway: `10.22.0.129`
- Plantilla: Debian 13
- Disco: 6 GB en `local-lvm`
- RAM: 512 MB
- CPU: 1 core
- Uso: BIND9

Las claves SSH de `vcorp-auditor` y `vcorp_sysadmin` se cargan desde `configs/ssh`.

## Inventario generado

El recurso `local_file.ansible_inventory` escribe:

```text
automation/ansible/inventories/proxmox_lxc.yml
```

Ese fichero contiene:

- grupo `terraform_services` con la MAC y la IP de cada servicio;
- grupo `kea_dhcp` con `dhcp01`;
- grupo `bind_dns` con `dns01`.

Git lo ignora porque se regenera en cada `apply`. No se edita a mano.

## Estado y secretos

El estado de Terraform, los planes, los tfvars locales y el token no se versionan. El fichero `.terraform.lock.hcl` sí se versiona para fijar las versiones de los proveedores.
