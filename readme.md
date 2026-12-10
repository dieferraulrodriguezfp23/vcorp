# VirtualCorp — Delegación 22

Proyecto de la delegación 22 de VirtualCorp (`10.22.0.0/16`). El laboratorio se monta con VirtualBox, routers MikroTik RouterOS CHR, Proxmox VE, Terraform, Ansible y servicios de red Kea/BIND9.

La idea no es solo que la infraestructura funcione una vez, sino que cualquier persona pueda entenderla, montarla, probarla y mantenerla.

## Estado del proyecto

| Bloque | Estado | Resumen |
| --- | --- | --- |
| Actividad 1 — Routers | Terminada | Cuatro routers CHR, direccionamiento, RIP, NAT solo en `router0`, SSH con claves y acceso del profesor. |
| Actividad 2 — Templates y equipamiento | Terminada | Templates Debian Server/Desktop, `pve01` con Proxmox VE y 28 clones enlazados. |
| Actividad 3 — Ansible y WireGuard | Terminada | Arranque/parada idempotente de routers, VPN en `router0` y cliente generado fuera de Git. |
| Actividad DHCP — Terraform y Kea | Terminada | LXC `dhcp01`, Kea DHCPv4, reservas por MAC y relays en los routers. |
| Actividad DNS — Terraform y BIND9 | Terminada | LXC `dns01`, zonas directas e inversas, recursión controlada y reenvío externo. |

Etiquetas publicadas: `deploy_equipment`, `VPN`, `DHCP` y `DNS`.

## Topología y direcciones

| Router | Puerto SSH | Interfaces y direcciones |
| --- | --- | --- |
| `router0` | `2200` | `ether2` `rt0_1`: `10.22.0.225/30`; `ether3` `dmz`: `10.22.0.193/27` |
| `router1` | — | `ether2` `rt0_1`: `10.22.0.226/30`; `ether3` `rt1_2`: `10.22.0.229/30`; `ether4` `pl0`: `10.22.0.1/25`; `ether5` `privada`: `10.22.0.129/26` |
| `router2` | — | `ether2` `rt1_2`: `10.22.0.230/30`; `ether3` `rt2_3`: `10.22.0.233/30`; `ether4` `pl1`: `10.22.1.1/24`; `ether5` `pl2`: `10.22.2.1/24` |
| `router3` | — | `ether2` `rt2_3`: `10.22.0.234/30`; `ether3` `pl3`: `10.22.3.1/25`; `ether4` `pl3_direccio`: `10.22.3.129/25` |

`router0` es la puerta de enlace a Internet y el único router con NAT. Los routers 1 a 3 tienen una ruta por defecto hacia `router0` y usan redes internas de VirtualBox.

### Subredes

| Zona | Subred |
| --- | --- |
| Planta baja general | `10.22.0.0/25` |
| Zona privada / CPD | `10.22.0.128/26` |
| DMZ | `10.22.0.192/27` |
| Planta 1 | `10.22.1.0/24` |
| Planta 2 | `10.22.2.0/24` |
| Planta 3 | `10.22.3.0/24` |
| Dirección | `10.22.3.128/25` |
| Enlaces `rt0_1`, `rt1_2`, `rt2_3` | `10.22.0.224/30`, `10.22.0.228/30`, `10.22.0.232/30` |

### Servicios y reservas

| Equipo | Dirección | Tipo |
| --- | --- | --- |
| `pve01` | `10.22.0.133/26` | Estática |
| `dbsrv` | `10.22.0.134` | Reserva Kea |
| `infosrv` | `10.22.0.135` | Reserva Kea |
| `dhcp01` | `10.22.0.136/26` | Estática |
| `dns01` | `10.22.0.137` | Reserva Kea por MAC |
| `websrv` | `10.22.0.197` | Reserva Kea |
| `printer0`–`printer3` | `10.22.0.65`, `10.22.1.65`, `10.22.2.65`, `10.22.3.65` | Reserva Kea |
| Cliente VPN | `10.22.10.2/24` | WireGuard |

El plan completo, con MACs y roles, está en [`configs/address-plan.tsv`](configs/address-plan.tsv).

## Estructura del repositorio

```text
VirtualCorp-student/
├── Makefile
├── readme.md
├── .env.example
├── automation/
│   ├── ansible/
│   │   ├── ansible.cfg
│   │   ├── inventories/
│   │   │   ├── lab.yml
│   │   │   └── proxmox_lxc.yml      # generado por Terraform, ignorado por Git
│   │   ├── playbooks/
│   │   └── roles/
│   └── scripts/bootstrap/
├── configs/
│   ├── address-plan.tsv
│   ├── inventory/equipment.csv
│   ├── preseed/
│   ├── proxmox/
│   └── ssh/
├── docs/
│   ├── components.md
│   ├── deployment.md
│   ├── dhcp-dns.md
│   ├── guia-actividades-1-2.md
│   └── statement.html
└── infrastructure/
    ├── bash/
    │   ├── equipment/
    │   └── templates/
    └── terraform/proxmox/
        ├── main.tf
        ├── variables.tf
        └── README.md
```

## Requisitos

- GNU Make.
- VirtualBox con `VBoxManage` en el `PATH`.
- Cliente OpenSSH.
- `curl`, `unzip` y `sha256sum`.
- Terraform 1.6 o posterior.
- Ansible con las colecciones de `automation/ansible/requirements.yml`.
- Acceso a la API de Proxmox por el túnel WireGuard.

## Puesta en marcha

### 1. Configurar el entorno y las claves

```bash
cp .env.example .env
make ssh-keys
```

`.env` guarda rutas y versiones locales; Git lo ignora. Las claves privadas viven en `~/.ssh` y las públicas en `configs/ssh/`.

### 2. Desplegar routers, templates y equipamiento

```bash
make deploy-routers
make create_templates
make deploy_equipment
```

`deploy_equipment` instala `pve01` con Proxmox VE y crea los 28 clones enlazados.

Para arrancar un laboratorio ya desplegado antes del examen, sigue [`docs/arranque-examen.md`](docs/arranque-examen.md).

### 3. Arrancar el laboratorio

```bash
make ansible-start-routers
VBoxManage startvm pve01 --type headless
```

### 4. Activar el túnel WireGuard del host

El fichero del cliente se genera en `artifacts/vpn/vcorp-router0.conf` y no se sube a Git. Con el túnel activo, el host puede llegar a `10.22.0.133`, `10.22.0.136` y `10.22.0.137`:

```bash
sudo wg-quick up "$PWD/artifacts/vpn/vcorp-router0.conf"
ip -br addr show vcorp-router0
```

### 5. Desplegar DHCP y DNS

```bash
make deploy_dhcp
make deploy_dns
```

Cada target ejecuta Terraform, ajusta el LXC en Proxmox y aplica Ansible. Los scripts comprueban que `vcorp-router0` esté activa antes de empezar.

### 6. Comprobar los servicios

```bash
dig @10.22.0.137 websrv.dieferraulrodriguezfp23.com
dig @10.22.0.137 dbsrv.dieferraulrodriguezfp23.lan
dig @10.22.0.137 -x 10.22.0.134
dig @10.22.0.137 example.com
```

Desde un cliente con DHCP:

```bash
cat /etc/resolv.conf
getent hosts websrv.dieferraulrodriguezfp23.com
```

## DHCP y DNS

### DHCP

- `dhcp01` es un LXC Debian 13 en la red privada, IP `10.22.0.136/26`.
- Kea DHCPv4 entrega direcciones en DMZ, privada, plantas 0–3 y dirección.
- Los routers tienen relays DHCP porque DHCP es broadcast y no cruza routers.
- Las reservas se hacen por MAC; `dns01` se reserva desde el inventario que genera Terraform.
- Configuración del contenedor: `/etc/kea/kea-dhcp4.conf`.
- Plantilla del repositorio: `automation/ansible/roles/kea_dhcp/templates/kea-dhcp4.conf.j2`.
- Datos de subredes y reservas: `automation/ansible/roles/kea_dhcp/defaults/main.yml`.

### DNS

- `dns01` es un LXC Debian 13 en la red privada, IP `10.22.0.137/26`.
- BIND9 sirve las zonas `dieferraulrodriguezfp23.com` y `dieferraulrodriguezfp23.lan`.
- Hay subzonas por planta (`planta00`–`planta03`) y zonas inversas para `10.22.0.0/24`, `10.22.1.0/24`, `10.22.2.0/24` y `10.22.3.0/24`.
- Los clientes reciben `10.22.0.137` como DNS por DHCP.
- BIND solo recursa para `10.22.0.0/16` y el túnel `10.22.10.0/24`; el resto se reenvía a `8.8.8.8`.
- Configuración del contenedor: `/etc/bind/named.conf.options`, `/etc/bind/named.conf.local` y `/etc/bind/zones/db.*`.
- Plantillas del repositorio: `automation/ansible/roles/bind_dns/templates/`.
- Datos de zonas y registros: `automation/ansible/roles/bind_dns/defaults/main.yml`.

> **Importante:** no se edita `/etc/kea` ni `/etc/bind` a mano en el contenedor. Ansible regenera esos ficheros desde el repositorio. Para un cambio permanente, se modifica la plantilla o los defaults y se vuelve a ejecutar el target.

La guía detallada, con rutas, líneas y pruebas, está en [`docs/dhcp-dns.md`](docs/dhcp-dns.md).

## Acceso SSH

Administración con la clave personal:

```bash
ssh -i ~/.ssh/vcorp_sysadmin -p 2200 sysadmin@127.0.0.1
```

Acceso del profesor con su clave privada:

```bash
ssh -i /ruta/a/vcorp_auditor -p 2200 vcorp_auditor@127.0.0.1
```

La autenticación por contraseña está desactivada en los routers. En los LXC se entra como `root` con `vcorp_sysadmin`.

## Targets disponibles

```bash
make                         # ayuda
make deploy-routers          # crea y configura los routers
make delete-routers          # borra el grupo de routers
make reset-routers           # borra y vuelve a desplegar los routers
make ssh-keys                # genera las claves SSH
make create_templates        # crea los templates Debian
make deploy_pve01            # instala pve01
make deploy_equipment        # despliega los 28 clones
make delete_equipment        # borra el equipamiento
make ansible-start-routers   # arranca routers con Ansible
make ansible-stop-routers    # para routers con Ansible
make configure-wireguard     # configura WireGuard en router0
make test-wireguard          # prueba la VPN desde pve01
make deploy_dhcp             # crea dhcp01, Kea y relays
make deploy_dns              # crea dns01 y configura BIND9
```

## Documentación

- [`docs/arranque-examen.md`](docs/arranque-examen.md): orden de arranque, comprobaciones y clientes de prueba para el examen.
- [`docs/deployment.md`](docs/deployment.md): despliegue, decisiones, pruebas y problemas encontrados.
- [`docs/dhcp-dns.md`](docs/dhcp-dns.md): DHCP, DNS, rutas `/etc/kea` y `/etc/bind`, líneas importantes y validación.
- [`docs/components.md`](docs/components.md): estructura y finalidad de los ficheros.
- [`docs/guia-actividades-1-2.md`](docs/guia-actividades-1-2.md): guía de routers, templates y equipamiento.
- [`docs/statement.html`](docs/statement.html): enunciado original.

## Seguridad

- Las claves privadas, `.env`, tokens de Proxmox, contraseñas, ISOs y discos de VirtualBox no se suben a Git.
- El inventario generado `automation/ansible/inventories/proxmox_lxc.yml` y el estado de Terraform están ignorados.
- Las claves públicas sí se versionan para poder reconstruir el acceso.
- No se debe abrir BIND a recursión pública; `allow-recursion` está limitado a las redes internas y al túnel.

## Repetir el despliegue

```bash
make reset-routers
make deploy_equipment
make ansible-start-routers
VBoxManage startvm pve01 --type headless
sudo wg-quick up "$PWD/artifacts/vpn/vcorp-router0.conf"
make deploy_dhcp
make deploy_dns
```

Antes de repetir Terraform conviene comprobar que el plan no destruye recursos que se quieren conservar:

```bash
cd infrastructure/terraform/proxmox
terraform init
terraform plan
```
