variable "proxmox_endpoint" {
  description = "URL base de la API de Proxmox VE, sin /api2/json."
  type        = string
}

variable "proxmox_api_token" {
  description = "Token API de Terraform en Proxmox. Proporcionarlo con TF_VAR_proxmox_api_token o un tfvars local protegido."
  type        = string
  sensitive   = true
}

variable "proxmox_node" {
  description = "Nodo Proxmox donde se crea el contenedor."
  type        = string
  default     = "pve01"
}

variable "lxc_template" {
  description = "Plantilla LXC Debian 13 ya descargada en el almacenamiento local de Proxmox."
  type        = string
  default     = "local:vztmpl/debian-13-standard_13.6-1_amd64.tar.zst"
}

variable "dhcp01_vm_id" {
  description = "ID único del contenedor dhcp01 en Proxmox."
  type        = number
  default     = 201
}

variable "dhcp01_hostname" {
  description = "Hostname del contenedor dhcp01."
  type        = string
  default     = "dhcp01"
}

variable "dhcp01_ip" {
  description = "Dirección estática IPv4 de dhcp01."
  type        = string
  default     = "10.22.0.136/26"
}

variable "dhcp01_gateway" {
  description = "Gateway de dhcp01."
  type        = string
  default     = "10.22.0.129"
}

variable "dhcp01_bridge" {
  description = "Puente Proxmox conectado a la red privada."
  type        = string
  default     = "vmbr0"
}

variable "dhcp01_dns" {
  description = "Servidores DNS provisionales usados solo para el bootstrap de dhcp01."
  type        = list(string)
  default     = ["8.8.8.8"]
}

variable "dhcp01_datastore" {
  description = "Almacenamiento Proxmox para el disco raíz de dhcp01. Debe soportar contenedores, por ejemplo LVM-thin."
  type        = string
  default     = "local-lvm"
}

variable "dns01_vm_id" {
  description = "ID único del contenedor dns01 en Proxmox."
  type        = number
  default     = 202
}

variable "dns01_hostname" {
  description = "Hostname del contenedor dns01."
  type        = string
  default     = "dns01"
}

variable "dns01_mac" {
  description = "MAC fija y local para la reserva DHCP de dns01."
  type        = string
  default     = "02:00:00:00:00:89"
}

variable "dns01_dns" {
  description = "DNS del contenedor dns01. Se deja en loopback porque BIND escucha ahí."
  type        = list(string)
  default     = ["127.0.0.1"]
}

variable "dns01_datastore" {
  description = "Almacenamiento Proxmox para el disco raíz de dns01."
  type        = string
  default     = "local-lvm"
}
