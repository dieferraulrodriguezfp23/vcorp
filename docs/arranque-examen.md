# Arranque para el examen

Runbook para levantar el laboratorio y comprobar que routers, Proxmox, DHCP y DNS están listos antes de presentar el proyecto.

## 1. Arranque base

```bash
cd /home/ufmn/Documents/ASIX2/M0374/VirtualCorp-student

# Routers
make ansible-start-routers

# Proxmox
VBoxManage startvm pve01 --type headless
```

Espera entre 45 y 90 segundos. Los routers deben estar arrancados antes de que `pve01` intente dar red a los LXC.

```bash
VBoxManage list runningvms | grep -E 'router|pve01'
```

## 2. Activar WireGuard en el host

El fichero del cliente está fuera de Git:

```bash
sudo wg-quick up "$PWD/artifacts/vpn/vcorp-router0.conf"
ip -br addr show vcorp-router0
```

Si la interfaz ya existe, no hace falta repetirlo. Comprueba la ruta:

```bash
ping -c 2 10.22.0.133
ping -c 2 10.22.0.136
ping -c 2 10.22.0.137
```

Si no responde, revisa que los routers y `pve01` hayan arrancado y que el túnel esté activo.

## 3. Comprobar los LXC

```bash
ssh -i ~/.ssh/vcorp_sysadmin root@10.22.0.133 'pct list'
```

Deben aparecer `dhcp01` (201) y `dns01` (202) en `running`. Si alguno está parado:

```bash
ssh -i ~/.ssh/vcorp_sysadmin root@10.22.0.133 'pct start 201; pct start 202'
```

## 4. Servicios DHCP y DNS

Si la configuración ya está desplegada, basta con comprobar servicios. Si quieres reaplicar la configuración antes del examen:

```bash
make deploy_dhcp
make deploy_dns
```

`deploy_dns` reinicia `dns01` y vuelve a sincronizar Kea; es normal que tarde un par de minutos. Si no quieres reaplicar Terraform/Ansible, puedes reiniciar solo los servicios:

```bash
ssh -i ~/.ssh/vcorp_sysadmin root@10.22.0.136 'systemctl restart kea-dhcp4-server'
ssh -i ~/.ssh/vcorp_sysadmin root@10.22.0.137 'systemctl restart named'
```

Al terminar, comprueba:

```bash
ssh -i ~/.ssh/vcorp_sysadmin root@10.22.0.136 \
  'systemctl status kea-dhcp4-server --no-pager'
ssh -i ~/.ssh/vcorp_sysadmin root@10.22.0.137 \
  'systemctl status named --no-pager'
```

Sockets:

```bash
ssh -i ~/.ssh/vcorp_sysadmin root@10.22.0.136 'ss -ulpn | grep :67'
ssh -i ~/.ssh/vcorp_sysadmin root@10.22.0.137 'ss -ulpn | grep :53'
```

## 5. Validar DNS

```bash
dig @10.22.0.137 websrv.dieferraulrodriguezfp23.com A
dig @10.22.0.137 dbsrv.dieferraulrodriguezfp23.lan A
dig @10.22.0.137 printer.planta02.dieferraulrodriguezfp23.lan A
dig @10.22.0.137 -x 10.22.0.134
dig @10.22.0.137 example.com A
```

Resultado esperado:

- `websrv...` → `10.22.0.197`.
- `dbsrv...` → `10.22.0.134`.
- `printer.planta02...` → `10.22.2.65`.
- PTR de `10.22.0.134` → `dbsrv.dieferraulrodriguezfp23.lan`.
- `example.com` resuelve por el forwarder `8.8.8.8`.

## 6. Cliente de prueba

Para enseñar DHCP y DNS desde un cliente real:

```bash
VBoxManage startvm dbsrv --type headless
```

Espera a que arranque y entra:

```bash
ssh -i ~/.ssh/vcorp_sysadmin sysadmin@10.22.0.134
```

Dentro del cliente:

```bash
ip -4 addr show
ip route
cat /etc/resolv.conf
getent hosts websrv.dieferraulrodriguezfp23.com
getent hosts 10.22.0.134
getent hosts example.com
```

Debe tener una IP de su red, puerta de enlace correcta y `nameserver 10.22.0.137`.

### Un cliente por segmento

Si el profesor pide demostrar todas las redes, arranca uno de cada una:

```bash
for vm in dbsrv websrv printer0 dev-pl1-01 dev-pl2-01 corp-pl3-01 dir-pl3-01; do
  VBoxManage startvm "$vm" --type headless 2>/dev/null || true
done
```

Direcciones esperadas:

| Cliente | Red | IP |
| --- | --- | --- |
| `dbsrv` | Privada | `10.22.0.134` |
| `websrv` | DMZ | `10.22.0.197` |
| `printer0` | Planta 0 | `10.22.0.65` |
| `dev-pl1-01` | Planta 1 | `10.22.1.2` |
| `dev-pl2-01` | Planta 2 | `10.22.2.2` |
| `corp-pl3-01` | Planta 3 | `10.22.3.2` |
| `dir-pl3-01` | Dirección | `10.22.3.3` |

En cada cliente:

```bash
cat /etc/resolv.conf
getent hosts websrv.dieferraulrodriguezfp23.com
getent hosts 10.22.0.134
```

## 7. Comprobaciones finales

```bash
# Routers y pve01
VBoxManage list runningvms

# LXC
ssh -i ~/.ssh/vcorp_sysadmin root@10.22.0.133 'pct list'

# Git
git status
git log --oneline --decorate -5
git tag -n
```

Debe estar todo limpio y los tags `deploy_equipment`, `VPN`, `DHCP` y `DNS` presentes.

## 8. Problemas rápidos

| Problema | Comprobación |
| --- | --- |
| `make deploy_*` dice que `vcorp-router0` no está activa | `sudo wg-quick up "$PWD/artifacts/vpn/vcorp-router0.conf"` |
| No hay ping a `10.22.0.133` | Routers apagados, `pve01` apagado o túnel caído |
| `dhcp01` no escucha en `:67` | `systemctl restart kea-dhcp4-server`; el drop-in espera a `eth0` |
| `dns01` no escucha en `:53` | `systemctl restart named`; el drop-in espera `10.22.0.137` |
| Un cliente no tiene IP | Comprobar relay en el router y que Kea esté activo; renovar con `sudo systemctl restart networking` |
| DNS interno no resuelve | `named-checkconf`, `named-checkzone` y revisar que el serial se haya incrementado |
| No se puede entrar por SSH a un cliente | Comprobar que la VM ha arrancado y que la IP es la esperada |

## 9. Orden recomendado antes del examen

1. Arrancar routers.
2. Arrancar `pve01`.
3. Levantar WireGuard.
4. Comprobar LXC y servicios.
5. Validar DNS.
6. Arrancar un cliente de cada red.
7. Abrir la guía privada y el apartado de rutas `/etc/kea` y `/etc/bind`.
8. Comprobar Git y tags.
