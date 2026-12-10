# Componentes del proyecto

Este documento explica qué hay en cada carpeta y para qué sirve cada fichero importante. El laboratorio usa máquinas de VirtualBox: routers MikroTik RouterOS CHR, templates Debian, el equipamiento de la delegación y dos servicios de red en LXC sobre Proxmox.

## Carpetas

```text
.
├── artifacts/
│   ├── images/
│   │   ├── chr/
│   │   ├── debian/
│   │   └── proxmox/
│   ├── preseed/
│   ├── secrets/
│   ├── terraform/
│   ├── vpn/
│   └── tools/
├── automation/
│   ├── ansible/
│   │   ├── ansible.cfg
│   │   ├── requirements.yml
│   │   ├── inventories/
│   │   ├── playbooks/
│   │   └── roles/
│   └── scripts/
│       └── bootstrap/
├── configs/
│   ├── inventory/
│   ├── preseed/
│   ├── proxmox/
│   ├── address-plan.tsv
│   └── ssh/
├── docs/
└── infrastructure/
    ├── bash/
    │   ├── equipment/
    │   └── templates/
    └── terraform/
```

| Carpeta | Para qué sirve |
| --- | --- |
| `artifacts/images/chr/` | Guarda la imagen de RouterOS CHR y otros ficheros generados. Git no los versiona; `.gitkeep` mantiene la carpeta. |
| `artifacts/images/debian/` | Guarda la ISO de Debian y los ficheros que se crean al hacer los templates. |
| `artifacts/images/proxmox/` | Guarda la ISO de Proxmox VE y la ISO preparada para instalar sin asistente. |
| `artifacts/preseed/` | Scripts de postinstalación generados a partir de `configs/preseed/`. |
| `artifacts/secrets/` | Contraseñas aleatorias de los templates. Git no las versiona. |
| `artifacts/terraform/` | Token de la API de Proxmox para Terraform. Git no lo versiona. |
| `artifacts/vpn/` | Claves y configuración del cliente WireGuard. Git no lo versiona. |
| `artifacts/tools/` | Herramientas locales para preparar Proxmox cuando no están en el sistema. |
| `automation/ansible/` | Ansible para routers, WireGuard, Kea DHCP, relays y BIND9. |
| `automation/scripts/bootstrap/` | Scripts de arranque anteriores a Ansible. |
| `configs/inventory/` | Inventario declarativo de las máquinas que crea `deploy_equipment`. |
| `configs/address-plan.tsv` | Plan de direcciones y MACs usadas por Kea para reservas DHCP. |
| `configs/preseed/` | Preseeds de Debian Server y Desktop y plantilla de postinstalación. |
| `configs/proxmox/` | Plantilla del answer file usado para instalar Proxmox VE sin intervención. |
| `infrastructure/terraform/proxmox/` | Proyecto Terraform que crea y mantiene `dhcp01` y `dns01`. |
| `configs/ssh/` | Claves públicas que usan los scripts y las cuentas de los equipos. Las privadas están en `~/.ssh`. |
| `docs/` | Documentación: guía de despliegue, enunciado, componentes y evidencias. |
| `infrastructure/bash/` | Scripts que crean las máquinas, conectan las redes y configuran RouterOS y los templates. |
| `infrastructure/bash/equipment/` | Scripts para crear `pve01` y desplegar los clones enlazados del equipamiento. |
| `infrastructure/bash/templates/` | Scripts para crear, continuar y preparar los templates Debian. |
| `infrastructure/terraform/` | Proyecto Terraform de los servicios de Proxmox. |

## Ficheros principales

### Raíz del repositorio

| Fichero | Para qué sirve |
| --- | --- |
| `Makefile` | Tiene los targets de ayuda, despliegue, borrado, claves SSH y templates. Carga la configuración de `.env`. |
| `.env.example` | Ejemplo de configuración: rutas, claves, versiones de imágenes, grupos de VirtualBox y parámetros de los templates. Se copia a `.env`. |
| `.gitignore` | Evita subir configuración local, claves privadas, imágenes, datos de VirtualBox, backups y temporales. |
| `readme.md` | Presentación, estado, requisitos, puesta en marcha y pruebas básicas. |

### `automation/scripts/bootstrap/`

| Fichero | Para qué sirve |
| --- | --- |
| `create_ssh_keys.sh` | Crea `vcorp_sysadmin` y `vcorp_mikrotik`. Las privadas se quedan en `~/.ssh` y las públicas se copian a `configs/ssh/`. La clave del profesor no se regenera. |
| `create_mikrotik_box.sh` | Utilidad antigua para empaquetar RouterOS como caja de Vagrant. El despliegue actual no la usa. |

### `automation/ansible/`

| Fichero o carpeta | Para qué sirve |
| --- | --- |
| `ansible.cfg` | Configura el inventario, los roles y SSH para Ansible. |
| `requirements.yml` | Declara las colecciones necesarias: `ansible.netcommon` y `community.routeros`. |
| `inventories/lab.yml` | Inventario del laboratorio: routers, relays DHCP, `dhcp01`, `dns01` y host temporal `pve01`. |
| `playbooks/start_routers.yml` | Arranca los routers con el rol `start_vm`. |
| `playbooks/stop_routers.yml` | Apaga los routers con el rol `stop_vm`. |
| `playbooks/configure_wireguard.yml` | Configura WireGuard en `router0` y genera los ficheros de cliente. |
| `playbooks/test_wireguard_pve01.yml` | Valida el túnel usando `pve01` como cliente temporal y limpia los accesos. |
| `roles/start_vm/` | Rol idempotente para iniciar una VM con `VBoxManage`. |
| `roles/stop_vm/` | Rol idempotente para apagar una VM con ACPI. |
| `roles/wireguard_server/` | Asegura interfaz, dirección, peer, firewall, RIP y port-forwarding de WireGuard en `router0`. |
| `roles/wireguard_client/` | Genera ficheros de cliente WireGuard fuera de Git. |
| `roles/kea_dhcp/` | Instala y configura Kea DHCPv4 con subredes, pools, reservas y opciones DNS. |
| `roles/dhcp_relay/` | Configura y verifica los relays DHCP de RouterOS para cada LAN. |
| `playbooks/configure_dhcp_dns.yml` | Aplica Kea en `dhcp01` y los relays en los routers. |
| `playbooks/configure_dns.yml` | Espera a `dns01`, resuelve su IP y aplica el rol `bind_dns`. |
| `roles/bind_dns/` | Instala y configura BIND9: opciones, zonas directas, inversas y validación. |
| `inventories/proxmox_lxc.yml` | Inventario generado por Terraform con MAC e IP de los servicios. Git lo ignora. |

### `configs/preseed/`

| Fichero | Para qué sirve |
| --- | --- |
| `debian-server-preseed.cfg` | Respuestas del instalador para Debian Server. Instala lo mínimo y SSH. |
| `debian-desktop-preseed.cfg` | Respuestas del instalador para Debian Desktop. Instala LXQt, LightDM y Falkon. |
| `debian-postinstall.sh.tmpl` | Plantilla de postinstalación basada en la de VirtualBox. Añade las claves SSH, la seguridad de SSH y el target por defecto. |

### `configs/inventory/`

| Fichero | Para qué sirve |
| --- | --- |
| `equipment.csv` | Inventario de servidores, impresoras y equipos de escritorio que crea `deploy_equipment`, con template, grupo y red interna. |

### `configs/proxmox/`

| Fichero | Para qué sirve |
| --- | --- |
| `pve01-answer.toml.tmpl` | Plantilla del answer file de Proxmox VE. El script genera la versión final con IP, gateway, DNS, MAC y claves públicas autorizadas. |

### `configs/ssh/`

| Fichero | Para qué sirve |
| --- | --- |
| `vcorp-auditor.pub` | Clave pública del profesor con el nombre del enunciado. |
| `vcorp_auditor.pub` | La misma clave, con el nombre que ya tenía el repositorio. |
| `vcorp_mikrotik.pub` | Clave pública compatible con RouterOS. |
| `vcorp_sysadmin.pub` | Clave pública de `sysadmin` y del bootstrap de los routers. |

### `infrastructure/bash/`

| Fichero | Para qué sirve |
| --- | --- |
| `common.sh` | Configuración común de VirtualBox, RouterOS, rutas y claves; funciones de log y de espera de SSH. |
| `router_base.sh` | Descarga CHR, crea las VMs y sus redes, hace el bootstrap por SSH, instala las claves y aplica la configuración. |
| `deploy_routers.sh` | Define los cuatro routers de la delegación 22 con sus redes, direcciones, puertas de enlace y NAT. |
| `equipment_common.sh` | Funciones para descargar y verificar imágenes, comprobar VMs, esperar el apagado y probar SSH con clave. |
| `del_vbox_group.sh` | Borra las VMs de un grupo de VirtualBox y de sus subgrupos. Puede borrar routers o todo el grupo raíz. |

### `infrastructure/bash/templates/`

| Fichero | Para qué sirve |
| --- | --- |
| `template_base.sh` | Crea, comprueba, reanuda y finaliza los templates Debian: descarga y verifica la ISO, instala sin asistente, añade claves SSH, apaga, quita NAT, conecta la red interna y crea el snapshot `base`. |
| `create_templates.sh` | Punto de entrada de `make create_templates`. Permite crear el de servidor, el de escritorio o los dos. |
| `resume_template.sh` | Punto de entrada de `make resume_template TEMPLATE_KIND=server|desktop` para terminar un template que quedó a medias o `saved`. |

### `infrastructure/terraform/proxmox/`

| Fichero | Para qué sirve |
| --- | --- |
| `main.tf` | Proveedores, LXC `dhcp01` y `dns01`, y generación del inventario de Ansible. |
| `variables.tf` | Endpoint, token API, nodo, plantilla, IP/MAC, gateway, bridge, disco y DNS de los contenedores. |
| `README.md` | Procedimiento de credenciales, init, plan, apply y comprobación. |
| `.terraform.lock.hcl` | Versión y hashes del proveedor. Se versiona. |

### `infrastructure/bash/equipment/`

| Fichero | Para qué sirve |
| --- | --- |
| `pve_base.sh` | Prepara las herramientas de Proxmox, genera el answer file, crea la ISO autoinstalable, instala `pve01` y lo valida con virtualización anidada. |
| `deploy_pve01.sh` | Punto de entrada para instalar solo `pve01`. |
| `deploy_equipment.sh` | Punto de entrada de `make deploy_equipment`: comprueba templates, instala `pve01` y crea los clones enlazados del inventario. |
| `delete_equipment.sh` | Borra los grupos de VirtualBox del equipamiento sin tocar routers ni templates. |
| `deploy_dhcp.sh` | Ejecuta Terraform, activa nesting en `dhcp01` y aplica Ansible para Kea y relays. |
| `deploy_dns.sh` | Ejecuta Terraform, activa nesting en `dns01`, sincroniza Kea y aplica BIND9. |

### `docs/`

| Fichero | Para qué sirve |
| --- | --- |
| `components.md` | Este documento: estructura y finalidad de los ficheros. |
| `deployment.md` | Despliegue de la delegación 22, estado, decisiones, pruebas y problemas. |
| `arranque-examen.md` | Runbook de arranque, comprobaciones y clientes de prueba para el examen. |
| `dhcp-dns.md` | Guía técnica de DHCP y DNS, rutas `/etc/kea` y `/etc/bind`, líneas importantes, cambios y pruebas. |
| `guia-actividades-1-2.md` | Guía completa para recrear desde cero la actividad 1 (routers) y la actividad 2 (templates, Proxmox y equipamiento). |
| `statement.html` | Enunciado original del proyecto. |

### `artifacts/images/chr/`

| Fichero | Para qué sirve |
| --- | --- |
| `.gitkeep` | Mantiene la carpeta en Git cuando no hay imágenes. Las imágenes y los discos no se versionan. |

## Flujo de trabajo

1. Copia `.env.example` a `.env` y cambia las rutas si hace falta.
2. Ejecuta `make ssh-keys` para crear las claves.
3. Ejecuta `make deploy-routers` para descargar CHR y crear los routers.
4. Ejecuta `make create_templates` para crear los templates Debian.
5. Ejecuta `make deploy_equipment` para instalar `pve01` con Proxmox VE y crear los clones del equipamiento.
6. Ejecuta `make configure-wireguard` y `make test-wireguard` para la VPN.
7. Activa el túnel del host con `sudo wg-quick up "$PWD/artifacts/vpn/vcorp-router0.conf"`.
8. Ejecuta `make deploy_dhcp` para crear `dhcp01` y configurar Kea y los relays.
9. Ejecuta `make deploy_dns` para crear `dns01` y configurar BIND9.
10. Usa `make delete-routers`, `make reset-routers`, `make delete_equipment` o `make deploy_pve01` para limpiar o rehacer partes concretas.
11. Lee `docs/guia-actividades-1-2.md` y `docs/dhcp-dns.md` para el procedimiento completo.
