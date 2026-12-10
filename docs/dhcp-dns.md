# DHCP y DNS: guía técnica, rutas y cambios

Esta guía explica los dos servicios de red del proyecto, qué ficheros se generan dentro de los contenedores y en qué línea del repositorio se cambia cada cosa.

> **IMPORTANTE:** <mark>/etc/kea</mark> y <mark>/etc/bind</mark> están **dentro de los contenedores** `dhcp01` y `dns01`. No forman parte del repositorio. Ansible los regenera desde las plantillas y defaults del repo; si se editan a mano, el siguiente `make deploy_dhcp` o `make deploy_dns` sobrescribe los cambios.

## Mapa rápido repositorio → contenedor

| Qué quiero cambiar | Fichero del repositorio | Destino real | Contenedor |
| --- | --- | --- | --- |
| Subredes, pools, reservas y DNS de Kea | `automation/ansible/roles/kea_dhcp/defaults/main.yml` | `/etc/kea/kea-dhcp4.conf` | `dhcp01` |
| Estructura JSON de Kea | `automation/ansible/roles/kea_dhcp/templates/kea-dhcp4.conf.j2` | `/etc/kea/kea-dhcp4.conf` | `dhcp01` |
| Relays DHCP de los routers | `automation/ansible/inventories/lab.yml` | Configuración RouterOS | `router0`–`router3` |
| Opciones globales de BIND | `automation/ansible/roles/bind_dns/templates/named.conf.options.j2` | `/etc/bind/named.conf.options` | `dns01` |
| Declaración de zonas | `automation/ansible/roles/bind_dns/templates/named.conf.local.j2` | `/etc/bind/named.conf.local` | `dns01` |
| Registros A y PTR | `automation/ansible/roles/bind_dns/defaults/main.yml` | `/etc/bind/zones/db.*` | `dns01` |
| Formato de una zona | `automation/ansible/roles/bind_dns/templates/zone.j2` | `/etc/bind/zones/db.*` | `dns01` |
| Inventario que usa Ansible | Generado por `infrastructure/terraform/proxmox/main.tf` | `automation/ansible/inventories/proxmox_lxc.yml` | Control |

## 1. DHCP con Kea

### Qué es `/etc/kea`

<mark>/etc/kea</mark> es el directorio de configuración del servidor Kea dentro de `dhcp01`. El fichero que se usa en este proyecto es:

```text
/etc/kea/kea-dhcp4.conf
```

Es un JSON con:

- interfaces donde escucha Kea;
- subredes que atiende;
- rangos o pools de direcciones;
- puerta de enlace y DNS que se entregan;
- reservas por MAC;
- nombre de dominio de cada red.

El estado de los alquileres no está ahí: Kea guarda los leases en:

```text
/var/lib/kea/kea-leases4.csv
```

### Dónde se define en el repositorio

Todo sale de `automation/ansible/roles/kea_dhcp/defaults/main.yml`:

| Líneas | Qué contienen |
| --- | --- |
| `2-5` | Opciones comunes: DNS `10.22.0.137`, dominio interno y dominio de la DMZ. |
| `7-12` | Bloque `Dhcp4`, interfaz `eth0` y socket UDP. |
| `13-30` | Subred DMZ `10.22.0.192/27`, gateway `10.22.0.193` y reserva de `websrv`. |
| `31-48` | Subred privada `10.22.0.128/26`, gateway `10.22.0.129`, reservas de `dbsrv` e `infosrv`. |
| `49-64` | Planta 0 `10.22.0.0/25`, gateway `10.22.0.1` y reserva de `printer0`. |
| `65-80` | Planta 1 `10.22.1.0/24`, gateway `10.22.1.1` y reserva de `printer1`. |
| `81-96` | Planta 2 `10.22.2.0/24`, gateway `10.22.2.1` y reserva de `printer2`. |
| `97-112` | Planta 3 `10.22.3.0/24`, gateway `10.22.3.1` y reserva de `printer3`. |
| `113-124` | Dirección `10.22.3.128/25`, gateway `10.22.3.129` y sin reservas fijas. |

La plantilla que convierte esos datos en JSON es `automation/ansible/roles/kea_dhcp/templates/kea-dhcp4.conf.j2`:

| Líneas | Qué hacen |
| --- | --- |
| `1` | Aviso de que el JSON lo genera Ansible. |
| `4-10` | Escribe la interfaz y el tipo de socket. |
| `12-20` | Recorre las subredes y sus pools. |
| `22-25` | Escribe las opciones de cada subred. |
| `27-31` | Escribe las reservas. La línea `28` añade las reservas de Terraform solo a la subred privada (`id == 2`). |
| `30` | Formato final de cada reserva: MAC, IP y hostname. |

El rol que instala, copia, valida y arranca Kea es `automation/ansible/roles/kea_dhcp/tasks/main.yml`:

| Líneas | Qué hacen |
| --- | --- |
| `2-8` | Instala `kea-dhcp4-server`. |
| `10-16` | Asegura que existe `/etc/kea`. |
| `18-44` | Crea un drop-in de systemd para esperar a que `eth0` esté levantada y reintentar si Kea arranca antes. |
| `46-60` | Construye reservas con los datos de Terraform: `dhcp01` y `dns01`. |
| `62-76` | Comprueba que no falten MAC/IP y que no haya IPs repetidas. |
| `76-84` | Copia el JSON a `/etc/kea/kea-dhcp4.conf`. |
| `86-93` | Valida con `kea-dhcp4 -t /etc/kea/kea-dhcp4.conf`. |
| `95-111` | Arranca el servicio y comprueba que escucha en `10.22.0.136:67`. |

### Arranque automático

Además de `/etc/kea`, el rol deja un drop-in de systemd:

```text
/etc/systemd/system/kea-dhcp4-server.service.d/wait-network.conf
```

Espera a que `eth0` esté `UP` antes de arrancar Kea y reintenta si falla. Sin esto, Kea puede quedar activo pero sin socket si el contenedor arranca antes que su interfaz.

BIND tiene el equivalente:

```text
/etc/systemd/system/named.service.d/wait-address.conf
```

Espera a que `eth0` tenga `10.22.0.137` y reintenta si named arranca antes de recibir la IP por DHCP.

### Reservas de Terraform

`dhcp01` tiene IP fija, pero `dns01` pide IP por DHCP. Para que siempre reciba `10.22.0.137`:

1. Terraform crea `dns01` con la MAC `02:00:00:00:00:89`.
2. Terraform escribe `automation/ansible/inventories/proxmox_lxc.yml`.
3. El rol `kea_dhcp` lee `vcorp_mac_address` del grupo `terraform_services`.
4. Kea añade la reserva a la subred privada.
5. La IP de `dns01` está en `lab.yml`, dentro de `terraform_service_ip_assignments`.

Ese inventario está ignorado por Git: se regenera en cada `terraform apply`.

### Relays DHCP

Los relays están en `automation/ansible/inventories/lab.yml`, líneas `50-102`. Cada router recibe:

- nombre del relay;
- interfaz de la LAN;
- dirección local del router;
- servidor DHCP `10.22.0.136`.

El rol `automation/ansible/roles/dhcp_relay/tasks/main.yml` crea o corrige las entradas con RouterOS y después verifica que siguen activas. Los routers hacen falta porque DHCP usa broadcast y no cruza de una LAN a otra.

### Cambios habituales en Kea

| Cambio | Dónde tocar |
| --- | --- |
| Cambiar el DNS que reciben los clientes | `kea_dhcp/defaults/main.yml`, línea `3`. |
| Cambiar el dominio interno | `kea_dhcp/defaults/main.yml`, línea `4`. |
| Cambiar el dominio de la DMZ | `kea_dhcp/defaults/main.yml`, línea `5`. |
| Añadir una reserva fija | Añadir otra entrada en `reservations` de la subred correspondiente. |
| Añadir una reserva creada por Terraform | Añadir el servicio en `main.tf`, su MAC en el inventario y su IP en `lab.yml`. |
| Añadir una subred nueva | Copiar un bloque `- id:` en `kea_config.Dhcp4.subnet4` y darle un `id` único. |
| Cambiar la interfaz de escucha | `kea_dhcp/defaults/main.yml`, líneas `10-11`. |
| Añadir un relay | `lab.yml`, dentro de `dhcp_relays` del router correspondiente. |

Después de cambiar:

```bash
make deploy_dhcp
```

Comprobaciones:

```bash
ssh -i ~/.ssh/vcorp_sysadmin root@10.22.0.136 \
  'kea-dhcp4 -t /etc/kea/kea-dhcp4.conf && systemctl status kea-dhcp4-server --no-pager'
```

## 2. DNS con BIND9

### Qué es `/etc/bind`

<mark>/etc/bind</mark> es el directorio de configuración de BIND dentro de `dns01`. En este proyecto se usan tres piezas:

| Ruta | Para qué sirve |
| --- | --- |
| `/etc/bind/named.conf.options` | Opciones globales: recursión, redes autorizadas, forwarders, `listen-on` y validación DNSSEC. |
| `/etc/bind/named.conf.local` | Declara qué zonas son maestras y en qué fichero está cada una. |
| `/etc/bind/zones/db.*` | Contiene los registros de cada zona: SOA, NS, A y PTR. |

También es importante `/etc/resolv.conf` dentro de `dns01`: Terraform lo deja en `127.0.0.1`; durante la instalación el rol pone temporalmente `1.1.1.1` y `8.8.8.8` para que `apt` funcione y, al terminar, vuelve a dejar `127.0.0.1`.

### Dónde se define en el repositorio

Los datos están en `automation/ansible/roles/bind_dns/defaults/main.yml`:

| Líneas | Qué contienen |
| --- | --- |
| `2-5` | Dominio interno, dominio de la DMZ, NS y correo del administrador. |
| `7` | Serial de las zonas. Se cambia al modificar registros. |
| `8` | IP donde escucha BIND: `10.22.0.137`. |
| `9-11` | Forwarder externo: `8.8.8.8`. |
| `12-15` | Redes que pueden consultar y recursar: `10.22.0.0/16`, `10.22.10.0/24` y `127.0.0.1`. |
| `17-70` | Definición de todas las zonas y sus registros. |

Zonas directas:

| Zona | Líneas | Fichero en `dns01` |
| --- | --- | --- |
| `dieferraulrodriguezfp23.com` | `19-23` | `/etc/bind/zones/db.com` |
| `dieferraulrodriguezfp23.lan` | `24-32` | `/etc/bind/zones/db.lan` |
| `planta00...lan` | `33-36` | `/etc/bind/zones/db.planta00` |
| `planta01...lan` | `37-40` | `/etc/bind/zones/db.planta01` |
| `planta02...lan` | `41-44` | `/etc/bind/zones/db.planta02` |
| `planta03...lan` | `45-48` | `/etc/bind/zones/db.planta03` |

Zonas inversas:

| Zona | Líneas | Fichero en `dns01` |
| --- | --- | --- |
| `0.22.10.in-addr.arpa` | `49-58` | `/etc/bind/zones/db.0.22.10` |
| `1.22.10.in-addr.arpa` | `59-62` | `/etc/bind/zones/db.1.22.10` |
| `2.22.10.in-addr.arpa` | `63-66` | `/etc/bind/zones/db.2.22.10` |
| `3.22.10.in-addr.arpa` | `67-70` | `/etc/bind/zones/db.3.22.10` |

Plantillas:

| Fichero | Líneas | Qué hacen |
| --- | --- | --- |
| `bind_dns/templates/named.conf.options.j2` | `1-15` | Genera `/etc/bind/named.conf.options`. Las líneas `5-6` limitan consultas y recursión; `8-10` definen reenvío, `forward only` y bloqueo de transferencias; `13` fija el `listen-on`. |
| `bind_dns/templates/named.conf.local.j2` | `1-6` | Genera `/etc/bind/named.conf.local` con una declaración `type master` por zona. |
| `bind_dns/templates/zone.j2` | `1-12` | Genera cada fichero de zona: TTL, SOA, serial, NS y registros. |

El rol que instala, copia, valida y arranca BIND es `automation/ansible/roles/bind_dns/tasks/main.yml`:

| Líneas | Qué hacen |
| --- | --- |
| `2-16` | Resuelve el problema de instalar BIND cuando `dns01` aún apunta a sí mismo: usa `1.1.1.1` y `8.8.8.8` solo mientras falta `/usr/sbin/named`. |
| `18-26` | Instala `bind9` y `bind9-utils`. |
| `28-54` | Crea un drop-in de systemd para esperar a que `eth0` tenga `10.22.0.137` y reintentar si named arranca antes. |
| `56-62` | Crea `/etc/bind/zones` con propietario `root:bind`. |
| `64-81` | Copia `named.conf.options` y `named.conf.local`. |
| `83-93` | Copia todos los ficheros de zona. |
| `95-110` | Valida con `named-checkconf` y `named-checkzone`. |
| `112-128` | Arranca `named` y comprueba que escucha en `10.22.0.137:53`. |
| `130-135` | Deja `/etc/resolv.conf` apuntando a `127.0.0.1`. |

### Cambios habituales en BIND

| Cambio | Dónde tocar |
| --- | --- |
| Añadir un registro A | `bind_dns/defaults/main.yml`, dentro de la zona directa que corresponda. |
| Añadir un PTR | `bind_dns/defaults/main.yml`, dentro de la zona inversa que corresponda. |
| Cambiar el serial | `bind_dns/defaults/main.yml`, línea `7`. Incrementarlo al cambiar registros. |
| Cambiar el DNS externo | `bind_dns/defaults/main.yml`, línea `11`. |
| Permitir otra red | `bind_dns/defaults/main.yml`, líneas `12-15`. |
| Cambiar la IP de escucha | `bind_dns/defaults/main.yml`, línea `8` y `main.tf` si cambia el contenedor. |
| Añadir una zona nueva | Añadir un bloque en `bind_zones` y, si es una red, su zona inversa. |
| Cambiar el nombre del servidor DNS | `bind_dns/defaults/main.yml`, línea `5`. |

Ejemplo de registro directo:

```yaml
- { name: "backup", type: "A", data: "10.22.0.140" }
```

Ejemplo de PTR para esa IP:

```yaml
- { name: "140", type: "PTR", data: "backup.dieferraulrodriguezfp23.lan." }
```

Después de cambiar:

```bash
make deploy_dns
```

Comprobaciones:

```bash
ssh -i ~/.ssh/vcorp_sysadmin root@10.22.0.137 \
  'named-checkconf /etc/bind/named.conf && systemctl status named --no-pager'
```

## 3. Despliegue completo

### Requisitos previos

```bash
make ansible-start-routers
VBoxManage startvm pve01 --type headless
sudo wg-quick up "$PWD/artifacts/vpn/vcorp-router0.conf"
ip -br addr show vcorp-router0
```

Los targets de Terraform necesitan la interfaz `vcorp-router0` para llegar a `pve01`.

### DHCP

```bash
make deploy_dhcp
```

El script:

1. Comprueba WireGuard y el token.
2. Ejecuta `terraform init`, `plan` y `apply`.
3. Activa `nesting` en el LXC y lo reinicia.
4. Espera SSH en `10.22.0.136`.
5. Aplica `configure_dhcp_dns.yml`: Kea y relays.

### DNS

```bash
make deploy_dns
```

El script:

1. Comprueba WireGuard y el token.
2. Ejecuta Terraform.
3. Activa `nesting` en el contenedor 202 y lo reinicia.
4. Espera SSH en `10.22.0.137`.
5. Sincroniza las reservas de Kea.
6. Aplica `configure_dns.yml` y configura BIND.

## 4. Validación

### DHCP

```bash
ssh -i ~/.ssh/vcorp_sysadmin root@10.22.0.136 \
  'systemctl status kea-dhcp4-server --no-pager'
ssh -i ~/.ssh/vcorp_sysadmin root@10.22.0.136 \
  'ss -ulpn | grep :67'
ssh -i ~/.ssh/vcorp_sysadmin root@10.22.0.136 \
  'tail -20 /var/lib/kea/kea-leases4.csv'
```

En un cliente:

```bash
ip -4 addr show
ip route
cat /etc/resolv.conf
```

En un router:

```text
/ip dhcp-relay print detail
```

### DNS

En `dns01`:

```bash
named-checkconf /etc/bind/named.conf
named-checkzone dieferraulrodriguezfp23.lan /etc/bind/zones/db.lan
systemctl status named --no-pager
ss -lunp | grep :53
```

Consultas:

```bash
dig @10.22.0.137 websrv.dieferraulrodriguezfp23.com
dig @10.22.0.137 dbsrv.dieferraulrodriguezfp23.lan
dig @10.22.0.137 printer.planta02.dieferraulrodriguezfp23.lan
dig @10.22.0.137 -x 10.22.0.134
dig @10.22.0.137 example.com
```

En un cliente:

```bash
getent hosts websrv.dieferraulrodriguezfp23.com
getent hosts 10.22.0.134
getent hosts example.com
```

## 5. Problemas frecuentes

| Síntoma | Causa probable | Solución |
| --- | --- | --- |
| `make deploy_dhcp` o `deploy_dns` dice que `vcorp-router0` no está activa | El túnel no está levantado | `sudo wg-quick up "$PWD/artifacts/vpn/vcorp-router0.conf"` |
| Terraform no llega a `10.22.0.133` | VPN caída o `pve01` apagado | Arrancar `pve01`, comprobar `ping 10.22.0.133` |
| `apt` falla al instalar BIND | `dns01` apunta a `10.22.0.137` antes de que BIND exista | El rol ya pone `1.1.1.1`/`8.8.8.8` mientras falta `/usr/sbin/named` |
| Kea no escucha en `10.22.0.136:67` | `eth0` aún no estaba listo | El rol comprueba el socket y reinicia el servicio |
| Un cliente no recibe IP | Relay mal configurado o Kea parado | Revisar `/ip dhcp-relay print detail` y `systemctl status kea-dhcp4-server` |
| BIND no escucha en `10.22.0.137:53` | Servicio parado o error de configuración | `named-checkconf`, `journalctl -u named`, reiniciar |
| Un nombre interno no resuelve | Registro A ausente o serial sin cambiar | Añadir registro en `defaults/main.yml`, subir serial y `make deploy_dns` |
| Un PTR no resuelve | Falta la entrada en la zona inversa | Añadir el PTR correspondiente |
| `dig` externo falla | Forwarder o salida a Internet caída | Comprobar `8.8.8.8`, NAT de `router0` y `forwarders` |
| Se editó `/etc/kea` o `/etc/bind` y se perdió el cambio | Ansible regenera los ficheros | Hacer el cambio en el repositorio y volver a desplegar |
| Kea está activo pero no escucha en `:67` | Arrancó antes que `eth0` | El drop-in `wait-network.conf` espera y reintenta; comprobar `systemctl status kea-dhcp4-server` |
| named está activo pero no escucha en `10.22.0.137:53` | Arrancó antes de recibir la IP | El drop-in `wait-address.conf` espera y reintenta; comprobar `systemctl status named` |

## 6. Resumen para el examen oral

- **DHCP:** Kea centraliza los leases en `dhcp01`; los routers hacen relay porque DHCP es broadcast. Las reservas se identifican por MAC y los clientes reciben DNS `10.22.0.137`.
- **DNS:** BIND9 en `dns01` es autoritativo para las zonas internas y de la DMZ, resuelve también las zonas inversas y reenvía el resto a `8.8.8.8`. La recursión está limitada a las redes internas y al túnel.
- **Rutas clave:** <mark>/etc/kea/kea-dhcp4.conf</mark> es la configuración de Kea; <mark>/etc/bind/named.conf.options</mark>, <mark>/etc/bind/named.conf.local</mark> y <mark>/etc/bind/zones/db.*</mark> son la configuración de BIND.
- **Regla de oro:** no se edita dentro del contenedor; se edita el rol o los defaults y se ejecuta el target de Make.
- **Validación:** `kea-dhcp4 -t` para Kea, `named-checkconf`/`named-checkzone` para BIND y `dig` para comprobar directa, inversa y externa.
