<div align="center">

# L2 · DMZ aislada con actualizaciones controladas

### Laboratorio de Seguridad de Redes

**Segmentación VLAN · Firewall stateful · Control de acceso · Filtrado FQDN**

![FortiGate](https://img.shields.io/badge/FortiGate-7.0.3-CB2027?style=flat-square)
![Cisco](https://img.shields.io/badge/Cisco-IOSv%20%2F%20IOSvL2-049FD9?style=flat-square)
![Proxmox](https://img.shields.io/badge/Proxmox-VE-E57000?style=flat-square)
![GNS3](https://img.shields.io/badge/GNS3-Network%20Lab-245B89?style=flat-square)
![Ubuntu](https://img.shields.io/badge/Ubuntu-24.04%20LTS-E95420?style=flat-square)

**Elian Sterling Severino Mejía · 2025-1331**  
Instituto Tecnológico de Las Américas (ITLA) · 30 de noviembre de 2026

**Video de demostración**

[![Ver demostración en YouTube](https://img.shields.io/badge/YouTube-Ver%20demostraci%C3%B3n-FF0000?style=for-the-badge&logo=youtube&logoColor=white)](https://www.youtube.com/watch?v=Yetb3LS-ZoY)

[Enlace directo al video](https://www.youtube.com/watch?v=Yetb3LS-ZoY)

[Arquitectura](#arquitectura) · [Direccionamiento](#direccionamiento) · [Políticas](#políticas-de-seguridad) · [Validación](#validación-de-controles) · [Evidencias](#evidencias) · [Archivos](#archivos-del-proyecto)

</div>

---

## Resumen ejecutivo

Este laboratorio implementa una arquitectura de red segmentada en la que un servidor Ubuntu reside en una zona desmilitarizada (DMZ). FortiGate aplica el principio de mínimo privilegio: los usuarios acceden al servicio HTTPS, los administradores utilizan SSH y el servidor únicamente tiene autorización de salida HTTPS hacia las IP resueltas de los repositorios FQDN definidos. El resto del tráfico de salida se deniega y registra.

| Segmentación | Control de acceso | Salida controlada | Trazabilidad |
| :---: | :---: | :---: | :---: |
| 2 VLAN + DMZ | HTTPS / SSH | 2 FQDN autorizados | 9 políticas explícitas |

## Arquitectura

Proxmox VE aloja la VM de FortiGate (161), el controlador GNS3 (100) y tres contenedores LXC. El router ISP y el switch Cisco se ejecutan en GNS3; las interfaces Cloud conectan los segmentos con los bridges de Proxmox.

### Diagrama lógico

```mermaid
flowchart TD
    NET(["Internet / NAT de GNS3"]) --> R["R-ISP-20251331<br/>Cisco IOSv · NAT overload"]
    R -->|"Gi0/1 · vmbr4 · 10.13.31.0/30"| F["FGT-20251331<br/>FortiGate VM 161"]
    M["Gestión separada · vmbr0"] ---|"port1"| F
    F -->|"port3 · vmbr5 · trunk 802.1Q"| S["SW-20251331<br/>Cisco IOSvL2"]
    S -->|"Gi0/1 · vmbr6"| U["VLAN 10 · CT190<br/>Usuarios · 10.25.10.100"]
    S -->|"Gi0/2 · vmbr7"| A["VLAN 20 · CT191<br/>Administración · 10.25.20.100"]
    F -->|"port4 · vmbr8"| D["DMZ · CT192<br/>Ubuntu · 10.25.31.10<br/>Nginx + OpenSSH"]
    classDef fw fill:#b91c1c,color:#fff,stroke:#991b1b;
    classDef net fill:#1e3a5f,color:#fff,stroke:#17324f;
    classDef client fill:#e0f2fe,color:#0c4a6e,stroke:#0284c7;
    classDef dmz fill:#fef3c7,color:#78350f,stroke:#d97706;
    class F fw;
    class R,S net;
    class U,A client;
    class D dmz;
```

> El diagrama anterior es una representación documental. El enlace DMZ mediante vmbr8 existe directamente en Proxmox, fuera del lienzo de GNS3.

### Topología del laboratorio

![Topología anotada, versión preliminar](imagenes/03-topologia-gns3-preliminar.png)

*Captura original de la topología anotada en GNS3. La conexión de la DMZ mediante vmbr8 se complementa con el diagrama lógico anterior.*

## Direccionamiento

| Equipo / interfaz | IPv4 | Bridge / función |
|---|---|---|
| R-ISP-20251331 Gi0/0 | DHCP (192.168.122.25/24 observado) | GNS3 NAT |
| R-ISP-20251331 Gi0/1 | 10.13.31.1/30 | vmbr4 |
| FGT-20251331 port2 | 10.13.31.2/30 | vmbr4, WAN |
| FGT-20251331 port3 | Trunk 802.1Q | vmbr5 |
| VLAN10-USUARIOS | 10.25.10.1/24 | VLAN 10 |
| VLAN20-ADMIN | 10.25.20.1/24 | VLAN 20 |
| SW-20251331 SVI VLAN 20 | 10.25.20.2/24 | Gestión switch |
| PC-USUARIOS CT190 | 10.25.10.100/24 (DHCP) | vmbr6 |
| PC-ADMIN CT191 | 10.25.20.100/24 (DHCP) | vmbr7 |
| FGT-20251331 port4 | 10.25.31.1/28 | vmbr8, DMZ |
| SRV-WEB-DMZ CT192 | 10.25.31.10/28 | vmbr8, estática |
| FGT-20251331 port1 | DHCP, gestión separada | vmbr0 |

| Segmento | Gateway | Asignación |
|---|---|---|
| Usuarios · VLAN 10 | 10.25.10.1 | DHCP: 10.25.10.100–200 |
| Administración · VLAN 20 | 10.25.20.1 | DHCP: 10.25.20.100–200 |
| DMZ | 10.25.31.1 | Estática |
| WAN | 10.13.31.1 | Estática en FortiGate |

El direccionamiento utiliza los dígitos de la matrícula. El switch transporta las VLAN 10 y 20 por Gi0/0; Gi0/1 y Gi0/2 son puertos de acceso. FortiGate utiliza la ruta predeterminada vía 10.13.31.1 y el router ISP realiza NAT overload hacia GNS3 NAT.

## Implementación

| Etapa | Configuración realizada |
|---|---|
| Infraestructura | Bridges aislados vmbr4–vmbr8, VMs y contenedores LXC. |
| Switching | VLAN 10 y 20, trunk 802.1Q, puertos de acceso y SVI de gestión. |
| Routing | DHCP, gateways y ruta predeterminada en FortiGate; NAT en el router ISP. |
| Servicios | Nginx con TLS y OpenSSH con autenticación mediante clave pública. |
| Seguridad | Políticas de firewall, aislamiento DMZ, registro de sesiones y denegaciones. |
| Egress | DNS forwarding, objetos FQDN, HTTPS y SNAT de salida. |

Nginx escucha en TCP/80 y TCP/443 para demostrar que el bloqueo de HTTP se aplica en el firewall. OpenSSH permite el usuario `labadmin`, con acceso root y autenticación por contraseña deshabilitados. Los clientes confían en el certificado TLS de laboratorio.

## Políticas de seguridad

| ID | Política | Origen | Destino | Servicio | Acción | NAT |
|---|---|---|---|---|---|---|
| 1 | ALLOW-VLAN10-HTTPS | VLAN 10 | SRV-WEB-DMZ | HTTPS | ACCEPT | No |
| 2 | ALLOW-VLAN20-SSH | VLAN 20 | SRV-WEB-DMZ | SSH | ACCEPT | No |
| 3 | DENY-VLAN10-DMZ | VLAN 10 | DMZ | ALL | DENY | — |
| 4 | DENY-VLAN20-DMZ | VLAN 20 | DMZ | ALL | DENY | — |
| 5 | DENY-DMZ-VLAN10 | DMZ | VLAN 10 | ALL | DENY | — |
| 6 | DENY-DMZ-VLAN20 | DMZ | VLAN 20 | ALL | DENY | — |
| 7 | DENY-DMZ-MGMT | DMZ | port1 | ALL | DENY | — |
| 8 | ALLOW-DMZ-UPDATES | SRV-WEB-DMZ | GRP-UBUNTU-UPDATE | HTTPS | ACCEPT | Sí |
| 9 | DENY-DMZ-INTERNET | DMZ | WAN | ALL | DENY | — |

Las nueve políticas explícitas tienen logging habilitado. Las autorizaciones específicas preceden a las denegaciones del mismo par de interfaces. El seguimiento de estado permite respuestas de sesiones legítimas, sin habilitar conexiones nuevas desde DMZ hacia LAN. Las consultas DNS al gateway constituyen tráfico local al firewall.

![Vista final de las nueve políticas explícitas de FortiGate](imagenes/49-politicas-firewall-finales.png)

*Vista por pares de interfaces, con logging habilitado y únicamente HTTPS autorizado para las actualizaciones.*

## Validación de controles

### Acceso diferenciado

| Origen | HTTPS · TCP/443 | SSH · TCP/22 | HTTP · TCP/80 |
|---|:---:|:---:|:---:|
| VLAN 10 · Usuarios | Permitido (200 OK) | Bloqueado | Bloqueado |
| VLAN 20 · Administración | Bloqueado | Permitido (clave pública) | Bloqueado |

La prueba de terminal del 30/11/2026 a las 13:40 AST confirmó HTTPS 200 OK, timeout en TCP/22 y timeout en TCP/80 desde VLAN 10. Los registros individuales del firewall corroboran los tres resultados. La salida de terminal fue revisada, aunque no se dispone de una captura independiente de esa ejecución; la prueba posterior al reinicio también demuestra HTTPS 200 OK. VLAN 20 cuenta con sesión SSH autenticada y su registro de firewall.

| Origen | Puerto | Política | Resultado | Evidencia |
|---|---|---|---|---|
| 10.25.10.100 | 443 | 1 | Accept: session close | [Registro HTTPS](imagenes/39-log-https-permitido.png) |
| 10.25.10.100 | 22 | 3 | Deny: policy violation | [Registro SSH denegado](imagenes/41a-log-ssh-denegado.png) |
| 10.25.10.100 | 80 | 3 | Deny: policy violation | [Registro HTTP denegado](imagenes/41b-log-http-denegado.png) |
| 10.25.20.100 | 22 | 2 | Permitido, sesión de 22 s | [Registro SSH](imagenes/40-log-ssh-permitido.png) |

![Sesión SSH autenticada](imagenes/34-vlan20-ssh-permitido.png)

### Aislamiento DMZ

| Prueba iniciada desde DMZ | Resultado |
|---|---|
| ICMP hacia PC Usuarios y PC Administración | 100 % de pérdida |
| ICMP hacia SVI del switch | 100 % de pérdida |
| TCP/22 hacia ambas PCs | Timeout |
| Registros de FortiGate | Denegaciones asociadas a las políticas 5 y 6 |

![Registros de aislamiento](imagenes/42-log-aislamiento-dmz.png)

### Actualizaciones controladas

El servidor utiliza `10.25.31.1` como gateway y DNS. Los objetos `FQDN-UBUNTU-ARCHIVE` y `FQDN-UBUNTU-SECURITY` se agrupan en `GRP-UBUNTU-UPDATE`. La política 8 autoriza HTTPS y aplica SNAT a 10.13.31.2; la política 9 deniega el resto de la salida WAN.

| Destino / operación | Resultado observado |
|---|---|
| `archive.ubuntu.com` por HTTPS | Permitido |
| `security.ubuntu.com` por HTTPS | Permitido |
| `apt-get update` | Exitoso |
| Actualización de `tzdata` | Instalada |
| `www.google.com` y `github.com` por HTTPS | Bloqueados |
| Repositorio Ubuntu por HTTP | Bloqueado |

**Actualización real del paquete tzdata (30/11/2026):**

| Versión anterior | Versión instalada |
|---|---|
| `2024a-2ubuntu1` | `2026f-0ubuntu0.24.04.1` |

![Actualización de tzdata](imagenes/53-instalacion-actualizacion-real.png)

Tras retirar HTTP de la política de salida, se repitió la actualización de índices mediante HTTPS y se comprobó el bloqueo de HTTP.

![Detalle de NAT y HTTPS](imagenes/55b-log-actualizaciones-detalles.png)

## Resolución de incidencias

**Incidencia: TCP Checksum Offloading en la red virtualizada.**

Aunque los gateways respondían a ICMP, las sesiones TCP/22 y TCP/443 expiraban. Las capturas de vmbr5 y vmbr8 mostraron paquetes SYN reenviados sin SYN-ACK. En Ubuntu aumentaron los contadores de errores de checksum de 30 a 35.

| Métrica | Antes de la corrección | Después de la corrección |
|---|---|---|
| HTTPS desde VLAN 10 | Timeout | 200 OK |
| TCP/22 desde VLAN 20 | Timeout | Conexión establecida |
| Errores TCP acumulados | 30 → 35 | 35 → 35 |

Se desactivó TX checksum offloading en eth0 de CT190, CT191 y CT192, sin relajar las políticas de seguridad. Se asignó el hookscript `local:snippets/l2-checksum.sh` a los tres contenedores. Tras reiniciar CT190, CT191 y CT192 el 30/11/2026, se comprobó que los tres estaban en ejecución, conservaban sus direcciones IP y tenían `tx-checksumming: off`. HTTPS devolvió 200 OK y SSH autenticó a `labadmin` en `srv-web-dmz`. No fue necesario reaplicar manualmente la corrección.

![Validación de persistencia y servicios tras reinicio](imagenes/59-checksum-persistencia-verificada.png)

## Evidencias

Las capturas siguientes corresponden a la implementación real. Los grupos desplegables mantienen la documentación legible sin ocultar la evidencia técnica.



<details>
<summary><b>01 · Infraestructura, VLAN, DHCP y rutas</b> · 13 capturas</summary>

**Máquinas de Proxmox**

![Máquinas de Proxmox](imagenes/01-proxmox-maquinas.png)

**Bridges de Proxmox**

![Bridges de Proxmox](imagenes/02-proxmox-bridges.png)

**Interfaces del router ISP**

![Interfaces del router ISP](imagenes/04-isp-interfaces.png)

**Rutas, NAT y pruebas del router**

![Rutas, NAT y pruebas del router](imagenes/05-isp-rutas-nat-conectividad.png)

**VLAN, trunk, puertos y gestión del switch**

![VLAN, trunk, puertos y gestión del switch](imagenes/08-switch-vlan-trunk-puertos-gestion.png)

**Interfaces y rangos DHCP**

![Interfaces y rangos DHCP](imagenes/13-fortigate-interfaces.png)

**Dashboard de FortiGate: hostname y versión**

![Dashboard de FortiGate](imagenes/12-fortigate-dashboard.png)

**Tabla de enrutamiento: cinco redes conectadas y una ruta estática**

![Routing Monitor](imagenes/17-fortigate-routing-table.png)

**Asignaciones DHCP: VLAN 10 y VLAN 20**

![DHCP Monitor](imagenes/18-fortigate-dhcp-leases.png)

**Ruta estática de FortiGate**

![Ruta estática de FortiGate](imagenes/16-fortigate-ruta-estatica.png)

**IP DHCP de Usuarios y gateway**

![IP DHCP de Usuarios y gateway](imagenes/19-pc-usuarios-dhcp.png)

**IP DHCP de Administración y gateway**

![IP DHCP de Administración y gateway](imagenes/20-pc-admin-dhcp.png)

**Direccionamiento estático del servidor DMZ**

![Direccionamiento estático del servidor DMZ](imagenes/21-servidor-dmz-ip.png)

</details>

<details>
<summary><b>02 · Nginx, TLS y OpenSSH</b> · 6 capturas</summary>

**Servicios Nginx**

![Servicios Nginx](imagenes/22-nginx-servicios.png)

**HTTPS local**

![HTTPS local](imagenes/23-https-local.png)

**HTTP local**

![HTTP local](imagenes/24-http-local.png)

**Hardening SSH**

![Hardening SSH](imagenes/25-ssh-hardening.png)

**Servicio SSH**

![Servicio SSH](imagenes/26-ssh-servicio.png)

**Huella de clave pública**

![Huella de clave pública](imagenes/27-ssh-clave-publica.png)

</details>

<details>
<summary><b>03 · Objetos y políticas de acceso</b> · 4 capturas</summary>

**Objeto del servidor**

![Objeto del servidor](imagenes/28-objeto-servidor-dmz.png)

**Política HTTPS**

![Política HTTPS](imagenes/30a-politica-vlan10-https.png)

**Política SSH**

![Política SSH](imagenes/30b-politica-vlan20-ssh.png)

**Políticas de acceso y aislamiento durante la implementación**

![Políticas de acceso y aislamiento con logging](imagenes/30-politicas-acceso-aislamiento.png)

</details>

<details>
<summary><b>04 · Pruebas de acceso y aislamiento</b> · 7 capturas</summary>

**HTTP y HTTPS bloqueados en VLAN 20**

![HTTP y HTTPS bloqueados en VLAN 20](imagenes/35-vlan20-accesos-bloqueados.png)

**Pruebas de aislamiento**

![Pruebas de aislamiento](imagenes/37-aislamiento-dmz-lan.png)

**Registros filtrados de VLAN 10**

![Registros filtrados de VLAN 10](imagenes/41-logs-acceso-vlan10.png)

**HTTPS permitido, TCP/443**

![Detalle HTTPS permitido](imagenes/39-log-https-permitido.png)

**SSH denegado, TCP/22**

![Detalle SSH denegado](imagenes/41a-log-ssh-denegado.png)

**HTTP denegado, TCP/80**

![Detalle HTTP denegado](imagenes/41b-log-http-denegado.png)

**SSH permitido desde VLAN 20**

![Detalle SSH permitido](imagenes/40-log-ssh-permitido.png)

</details>

<details>
<summary><b>05 · DNS, FQDN y política de salida</b> · 6 capturas</summary>

**DNS del firewall**

![DNS del firewall](imagenes/43-fortigate-dns.png)

**DNS forwarding en DMZ**

![DNS forwarding en DMZ](imagenes/44-servicio-dns-dmz.png)

**Resolución DNS de repositorios**

![Resolución DNS de repositorios](imagenes/45-resolucion-dns-dmz.png)

**Objetos FQDN de Ubuntu**

![Objetos FQDN de Ubuntu](imagenes/46-fqdn-ubuntu-archive-security.png)

**Grupo de repositorios**

![Grupo de repositorios](imagenes/48-grupo-repositorios-ubuntu.png)

**Denegación explícita de salida**

![Denegación explícita de salida](imagenes/49b-politica-deny-dmz-internet.png)

</details>

<details>
<summary><b>06 · Actualizaciones y registros</b> · 5 capturas</summary>

**APT update**

![APT update](imagenes/52-apt-update-exitoso.png)

**Internet restringido**

![Internet restringido](imagenes/54-internet-restringido.png)

**Validación HTTPS exclusiva**

![Validación HTTPS exclusiva](imagenes/57-validacion-final-actualizaciones.png)

**Sesiones permitidas**

![Sesiones permitidas](imagenes/55-log-actualizaciones-permitidas.png)

**Denegaciones de salida**

![Denegaciones de salida](imagenes/56-log-internet-bloqueado.png)

</details>

## Archivos del proyecto

```text
L2-DMZ-2025-1331/
├── README.md
├── .gitignore
├── configuraciones/
│   ├── R-ISP-20251331.txt
│   ├── SW-20251331.txt
│   └── FGT-20251331.conf
├── imagenes/
│   └── 48 capturas de evidencia
└── scripts/
    ├── 01-configurar-nginx.sh
    ├── 02-configurar-ssh.sh
    ├── 03-distribuir-claves.sh
    ├── 04-corregir-checksum.sh
    └── 05-configurar-repositorios.sh
```

| Archivo | Descripción |
|---|---|
| [Configuración del router ISP](configuraciones/R-ISP-20251331.txt) | Cisco IOSv, interfaces, NAT y rutas. |
| [Configuración del switch](configuraciones/SW-20251331.txt) | Cisco IOSvL2, trunk y puertos de acceso. |
| [Configuración de FortiGate](configuraciones/FGT-20251331.conf) | Copia documental sanitizada del firewall. |
| [Scripts](scripts/) | Procedimientos de implementación reconstruidos. |
| [Capturas](imagenes/) | Evidencias originales de configuración y pruebas. |

La copia del firewall no es un respaldo restaurable: se eliminaron bloques sensibles. Los scripts se reconstruyeron a partir de los procedimientos del laboratorio; no son transcripciones certificadas ni se ejecutaron nuevamente durante la preparación documental. No se distribuyen claves privadas.

## Alcance y limitaciones

- La validación corresponde a IPv4. El filtrado FQDN utiliza direcciones IP resueltas y no garantiza exclusividad del nombre de dominio cuando se comparten IP.
- FortiOS 7.0.3 y el acceso HTTP de gestión se conservan exclusivamente para este entorno de laboratorio aislado; no constituyen una recomendación para producción.
- La instalación de una actualización individual no demuestra que el sistema operativo completo esté actualizado.

## Cierre de entrega

| Evidencia | Estado |
|---|---|
| Direccionamiento y segmentación | Implementados; hostname, tabla de rutas y leases DHCP documentados |
| Aislamiento DMZ | Pruebas y logs documentados |
| Acceso diferenciado | Pruebas y registros individuales documentados; falta captura independiente de la terminal VLAN 10 con las tres pruebas |
| Actualizaciones FQDN | Actualización, registros y vista final de nueve políticas documentados |
| Topología | Captura original anotada y diagrama lógico complementario; no se sustituyó la captura de GNS3 |
| Persistencia del offloading | Verificada tras reinicio de los tres contenedores |
| Video | [Demostración en YouTube](https://www.youtube.com/watch?v=Yetb3LS-ZoY) |
| Archivo de entrega | TXT preparado con las dos URL; entrega en plataforma académica a cargo del estudiante |

---

<div align="center">

**Elian Sterling Severino Mejía · 2025-1331**  
Seguridad de Redes · ITLA

[Volver al inicio](#l2--dmz-aislada-con-actualizaciones-controladas)

</div>
