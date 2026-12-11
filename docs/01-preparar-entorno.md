# PASO 1: Preparar el entorno

## Crear la VM

Zabbix va a vivir en una máquina nueva y no en las del proyecto 1 porque en el proyecto 3 también vigilará el dominio de Windows. Uso la VMnet1 que preparé en el proyecto 01, así que la red `192.168.60.0/24` ya está lista.

Creo la VM en VMware Workstation con **Archivo > Nueva máquina virtual > Típica** y elijo **Instalaré el sistema operativo más tarde**. Con la instalación fácil (**Easy Install**) no veo la pantalla de red y VMware crea su propio usuario, y yo necesito poner la IP en el instalador. En el asistente pongo Linux y Ubuntu de 64 bits, el nombre `vm-ubu-zbx` y un disco de 25 GB. Después abro **Personalizar hardware** y dejo estos valores:

| Campo | Valor |
|---|---|
| **Memoria** | `3072` MB |
| **Procesadores** | `1` |
| **Adaptador de red** | **NAT** (VMnet8) |
| **Agregar > Adaptador de red** | **Sólo host** (VMnet1) |
| **CD/DVD > Usar archivo de imagen ISO** | la ISO de Ubuntu Server 24.04 en `E:\Sistemas Operativos` |

Los adaptadores van siempre en este orden porque el sistema los numera así: el primero sale como `ens33` (Internet) y el segundo como `ens34` (la red del laboratorio). Si tengo que cambiarlos lo hago con la VM apagada en **VM > Configuración**.

Arranco la VM y sigo el instalador. Dejo el idioma y el teclado en `Español` y en la pantalla de red hago esto:

| Pantalla | Campo | Valor |
|---|---|---|
| Red | `ens33` | se queda en **DHCPv4** porque es la salida a Internet |
| Red | `ens34` > **Edit IPv4** | **IPv4 Method**: **Manual** |
| Red | `ens34` > **Edit IPv4** | **Subnet**: `192.168.60.0/24` |
| Red | `ens34` > **Edit IPv4** | **Address**: `192.168.60.62` |
| Configuración del perfil | **Su nombre**, **Nombre del servidor**, **Nombre de usuario** | `ciaoyaniz`, `vm-ubu-zbx` y `ciaoyaniz` |
| SSH | **Instalar servidor OpenSSH** | marcado |

La IP la pongo yo porque la red solo anfitrión no tiene DHCP y va a estar escrita en el frontend de Zabbix, en los agentes y en la conexión de VS Code. No pongo puerta de enlace ni DNS en `ens34` porque esa red no tiene salida y la ruta a Internet es la de `ens33`. En la pantalla de snaps no marco ninguno.

> [!note] Si el PC no llega a la VM
> La causa típica es una de tres: el Adaptador 2 no está en **Sólo host**, VMnet1 tiene otra subred o **Conectado** está desmarcado en el adaptador.

Cuando termina la instalación reinicio, retiro la ISO y entro por la consola de VMware. Es lo único que hago ahí:

```bash
id
# Tiene que salir ciaoyaniz con su UID
ip -br address show ens34
# Tiene que salir UP con 192.168.60.62/24
ss -tln sport = :22
# Tiene que salir una línea LISTEN: el servidor SSH escucha
```

### Dónde guarda Ubuntu la IP

> [!info] Cómo configura la red Ubuntu Server
> **Netplan** es el programa que configura la red en Ubuntu Server. Lee sus archivos YAML de `/etc/netplan/` y se los pasa al servicio de red del sistema. El instalador escribe lo que puse en la pantalla de red en `/etc/netplan/50-cloud-init.yaml` porque en una instalación de servidor **cloud-init** genera la red en el primer arranque. Por eso no escribo ningún archivo de Netplan a mano: ya lo hizo el instalador y solo compruebo que esté como quiero.

Veo el archivo con `sudo cat /etc/netplan/50-cloud-init.yaml` porque solo root puede leerlo. Tiene que tener `ens33` con `dhcp4` en `true` y `ens34` con `192.168.60.62/24`. Mi copia de referencia está en [50-cloud-init.yaml](../solucion/sistema/50-cloud-init.yaml). Si el que sale en la VM trae algún comentario más de cloud-init no importa.

## Actualizar el sistema

Actualizo todo en la consola de VMware antes de instalar nada y reinicio si se ha actualizado el núcleo:

```bash
sudo apt update && sudo apt full-upgrade -y
# full-upgrade también cambia dependencias y hace falta tras una instalación nueva
```

## Conectar VS Code

Este apartado es en el PC. Uso la clave `pc-windows` del proyecto 01 y no la vuelvo a crear, porque si la regenerara dejarían de entrar todas las VM que ya tengo montadas. Envío la clave pública a la VM desde PowerShell:

```powershell
type $env:USERPROFILE\.ssh\pc-windows.pub | ssh ciaoyaniz@192.168.60.62 "mkdir -p ~/.ssh && chmod 700 ~/.ssh && tr -d '\r' >> ~/.ssh/authorized_keys && chmod 600 ~/.ssh/authorized_keys"
# Envía la clave pública a la VM y pide la contraseña de ciaoyaniz por última vez
```

Copio [config](../solucion/sistema/config) a la carpeta `C:\Users\ciaoyaniz\.ssh\` del PC. Como ya tengo ese archivo del proyecto 01 no lo sustituyo y añado su bloque `Host vm-ubu-zbx` al final del que existe.

> [!note] Si la huella de la VM cambia
> Si recreo la VM con la misma IP SSH se niega a conectar porque la huella ya no coincide. Lo arreglo en el PC con `ssh-keygen -R 192.168.60.62` y `ssh-keygen -R vm-ubu-zbx`.

En VS Code uso **Remote-SSH: Connect to Host...** y elijo `vm-ubu-zbx`. Desde aquí todos los comandos de la VM los escribo en la terminal de VS Code.

## Carpeta del proyecto

Creo `~/alten-proyecto-02` con una carpeta `scripts` dentro y la abro en VS Code con `code ~/alten-proyecto-02`. Ahí copio los archivos de `solucion/` a medida que hacen falta.

Siguiente: [PASO 2: Instalar Docker](02-instalar-docker.md)
