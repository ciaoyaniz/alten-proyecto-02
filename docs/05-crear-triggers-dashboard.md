# PASO 5: Crear triggers y dashboard

Este paso lo hago en `vm-ubu-zbx` y en el frontend de Zabbix.

## Instalar stress-ng

Para comprobar que los triggers saltan necesito provocar los problemas a voluntad. Uso **stress-ng** para generar carga de CPU, de memoria o de disco durante el tiempo que le digo. Lo instalo en `vm-ubu-zbx` y copio [carga.sh](../solucion/scripts/carga.sh) a `~/alten-proyecto-02/scripts/`.

```bash
sudo apt install -y stress-ng
# Herramienta de carga que lanza carga.sh
```

El script recibe el tipo de carga (`cpu`, `ram` o `disco`) y dura 180 segundos salvo que le pase otro tiempo. Para la memoria no uso un porcentaje de `stress-ng` porque `--vm-bytes 90%` no llena la RAM de verdad. El script lee `MemAvailable` de `/proc/meminfo` y reserva el 98 % de lo que hay libre. Con el 90 % el kernel libera caché y manda memoria a la swap, la disponible se queda rondando el 15 % y el trigger no salta. Para el disco escribe con `O_DIRECT` porque salta la caché y deja la CPU esperando al disco. Con escrituras `sync` lo que sube es el tiempo de sistema y saltaría `CPU alta` en lugar del iowait.

## Item de CPU ocupada

No creo el trigger de CPU sobre `system.cpu.util[,user]`. VMware Workstation corre sobre la plataforma de Hyper-V cuando está activa y con la CPU al tope la VM reparte el tiempo entre usuario y sistema: el de usuario se queda alrededor del 30 % y el de sistema sube al 70 %, así que un trigger de usuario nunca pasaría del 80 %. Por eso mido todo lo que no es reposo ni espera de disco con un item calculado.

Antes de crearlo miro en **Monitoring > Latest data** del host `Zabbix server` que existen los items que voy a usar. Salen de la plantilla `Linux by Zabbix agent`:

| Item | Clave | Para qué |
|---|---|---|
| CPU idle time | `system.cpu.util[,idle]` | CPU en reposo |
| CPU iowait time | `system.cpu.util[,iowait]` | CPU esperando al disco |
| Available memory in % | `vm.memory.size[pavailable]` | Memoria disponible |

Creo el item calculado en **Data collection > Hosts > Zabbix server > Items > Create item**:

| Campo | Valor |
|---|---|
| **Name** | `CPU ocupada` |
| **Type** | **Calculated** |
| **Key** | `lab.cpu.busy` |
| **Formula** | `100-last(//system.cpu.util[,idle])-last(//system.cpu.util[,iowait])` |
| **Type of information** | **Numeric (float)** |
| **Units** | `%` |
| **Update interval** | `30s` |

Resto el reposo y la espera de disco al 100 % porque así cuento solo la CPU que trabaja de verdad, sea de usuario o de sistema.

## Los tres triggers

Los triggers los creo en **Data collection > Hosts > Zabbix server > Triggers > Create trigger**. Los tres con severidad **Average**, porque en el PASO 6 el aviso por correo parte de esa severidad:

| Name | Expression |
|---|---|
| `CPU alta en {HOST.NAME}` | `avg(/Zabbix server/lab.cpu.busy,1m)>80` |
| `RAM disponible baja en {HOST.NAME}` | `avg(/Zabbix server/vm.memory.size[pavailable],1m)<15` |
| `Disco saturado (iowait) en {HOST.NAME}` | `avg(/Zabbix server/system.cpu.util[,iowait],1m)>20` |

Uso la media del último minuto para que una lectura suelta no abra un problema. El umbral del disco es el `20` % de iowait y el de la RAM el `15` % disponible.

![La expresión del trigger de CPU alta partida en función, host, item, periodo y umbral](../img/anatomia-trigger-cpu.svg)

> ***Diagrama 03:*** el trigger de CPU saca la media del último minuto del item calculado en el host `Zabbix server` y se abre cuando pasa del 80 %.

## El dashboard

En **Dashboards > Create dashboard** creo `Carga de las VM` y le añado tres widgets con **Add widget**:

| Campo | Valor |
|---|---|
| **Type** | **Graph** |
| **Name** | `CPU`, `RAM disponible` y `iowait`, uno por widget |
| **Data set** | **Host pattern** `Zabbix server` y como **Item pattern** el item de cada trigger |

## Provocar cada problema

Lanzo las cargas una a una y espero a que cada problema pase a *RESOLVED* antes de la siguiente:

| Prueba | Comando | Tiene que pasar |
|---|---|---|
| CPU | `bash scripts/carga.sh cpu` | Se abre `CPU alta` en **Monitoring > Problems** |
| RAM | `bash scripts/carga.sh ram` | Se abre `RAM disponible baja` |
| Disco | `bash scripts/carga.sh disco` | Se abre `Disco saturado (iowait)` |

Cada carga dura tres minutos. Al terminar, el problema pasa a *RESOLVED* en uno o dos minutos y el widget del dashboard enseña la subida y la bajada.

## Dashboards del laboratorio

Este apartado lo hago en el PC y cuando ya están en Zabbix los hosts de los proyectos 1 a 5. Lo repito con `-Actualizar` cada vez que doy de alta las máquinas de un proyecto nuevo. El dashboard `Carga de las VM` solo enseña `vm-ubu-zbx`, así que añado un resumen y un dashboard por proyecto. Los creo con la API de Zabbix porque son muchos widgets y así puedo repetirlos iguales. Desde la carpeta `proyectos` lanzo [crear-dashboards.ps1](../solucion/scripts/crear-dashboards.ps1) y me pide el usuario y la contraseña de Zabbix:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\alten-proyecto-02\solucion\scripts\crear-dashboards.ps1
# Tiene que salir una línea CREADO por dashboard y acabar con TERMINADO
```

| Dashboard | Qué enseña |
|---|---|
| `LAB Resumen` | Disponibilidad de todas las máquinas, problemas activos, CPU y memoria, con la tabla de carga en orden de proyecto |
| `LAB P1 · Aplicación y PostgreSQL` | Las dos VM del proyecto 1: el contenedor `alten-app`, PostgreSQL, transacciones y carga |
| `LAB P2 · Zabbix, Docker y PostgreSQL` | El servidor de Zabbix y lo que vigila de las VM del proyecto 1: contenedor, PostgreSQL, CPU, RAM e iowait |
| `LAB P3 · Dominio Windows` | AD DS, DNS, DHCP, disco, latencia con el cliente y el propio cliente |
| `LAB P4 · SQL Server Always On` | Réplica principal, sincronización, quorum y testigo |
| `LAB P5 · PostgreSQL Patroni` | Rol de cada nodo, PRIMARY, retraso, timeline y etcd |
| `LAB P6 · Kubernetes` | Nodos, réplicas y respuesta de Nginx, solo si `vm-ubu-k8s` ya está dada de alta |
| `LAB P7 · Despliegue continuo` | Los tres contenedores, `/salud`, la versión desplegada y el actualizador, solo si `vm-ubu-web` ya está dada de alta |

Estas son todas las máquinas del laboratorio y el paso donde las doy de alta en Zabbix:

| Máquina | Proyecto | Dónde la doy de alta |
|---|---|---|
| `vm-ubu-app` y `vm-ubu-pgsql` | 1 | PASO 4 de este proyecto |
| `vm-ubu-zbx` (host `Zabbix server`) | 2 | PASO 4 de este proyecto |
| `vm-win-dc01` y `vm-w11-cli01` | 3 | PASO 7 del proyecto 3 |
| `vm-win-sql01` y `vm-win-sql02` | 4 | PASO 7 del proyecto 4 |
| `vm-ubu-pgsql01`, `vm-ubu-pgsql02` y `vm-ubu-pgsql03` | 5 | PASO 7 del proyecto 5 |
| `vm-ubu-k8s` | 6 | PASO 6 del proyecto 6 |
| `vm-ubu-web` | 7 | PASO 10 del proyecto 7 |

La tabla de carga de `LAB Resumen` se ordena con la macro `{$LAB.PROYECTO}` porque Zabbix no guarda en qué orden creé las máquinas. El script se la pone a cada host con el proyecto y el número de la máquina, por ejemplo `P1-1`.

El script no toca los dashboards que ya existen. Con `-Actualizar` deja los `LAB` como están en el archivo y se pierden los cambios que haya hecho en ellos desde el frontend. Los crea privados, así que solo los ve mi usuario y los administradores.

Las tarjetas cambian de color según el valor y llevan la hora de la última lectura. Si una VM está apagada algunas tarjetas se quedan con el último valor que llegó, y por eso miro siempre también la tarjeta del agente de esa VM.

Siguiente: [PASO 6: Configurar alertas por email](06-configurar-alertas-email.md)
