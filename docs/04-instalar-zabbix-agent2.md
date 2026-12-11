# PASO 4: Instalar Zabbix Agent 2

Este paso lo hago en las tres VM Linux y en el frontend de Zabbix. Cada apartado dice en qué máquina va.

## Instalar Agent 2

**Zabbix Agent 2** es el agente que corre en cada VM y contesta al server con la CPU, la RAM, el disco y lo que lean sus plugins. Lo instalo igual en las tres VM y fuera de Docker desde el repositorio oficial de la rama 7.4. Tiene que ser la misma rama que el server porque un repositorio de otra rama instalaría otra versión sin avisar.

En cada VM lanzo estos comandos:

```bash
wget https://repo.zabbix.com/zabbix/7.4/release/ubuntu/pool/main/z/zabbix-release/zabbix-release_latest_7.4+ubuntu24.04_all.deb
# Descarga el paquete que añade el repositorio de Zabbix 7.4 para Ubuntu 24.04
sudo dpkg -i zabbix-release_latest_7.4+ubuntu24.04_all.deb
# Instala el paquete y con él el repositorio
sudo apt update
# Lee el repositorio nuevo
sudo apt install -y zabbix-agent2
# Instala el agente
zabbix_agent2 -V
# Tiene que enseñar la versión 7.4.x, la misma rama que el server
```

## Configurar el agente

El archivo es `/etc/zabbix/zabbix_agent2.conf` y solo toco tres parámetros:

| Parámetro | Valor | Para qué |
|---|---|---|
| `Server` | IP o red desde la que el agente acepta al server | Si el server llega con otra IP el agente lo rechaza |
| `Hostname` | El nombre del host en el frontend | Tiene que coincidir letra por letra |
| `ServerActive` | Comentado | Solo uso comprobaciones pasivas |

> [!info] Cómo llega el server al agente
> En una comprobación pasiva el server abre una conexión al puerto `10050` del agente y le pregunta por un item. El agente compara la IP de origen de esa conexión con la lista de `Server=` y si no está la rechaza. Aquí el server corre en un contenedor, así que la IP de origen no es la de la VM sino la que Docker le da. Esa IP depende de a qué máquina se conecta, y por eso `Server=` no vale lo mismo en las tres VM. Por la misma razón el `127.0.0.1` de la interfaz que trae el host `Zabbix server` apunta al propio contenedor y no a la VM.

## Agente de vm-ubu-zbx

En `vm-ubu-zbx` pongo el nombre del host que ya trae Zabbix y dejo que el agente acepte al server desde el propio host y desde cualquier contenedor de `zbx-net`:

```bash
sudo sed -i -E 's|^Server=.*|Server=127.0.0.1,192.168.61.0/24|; s|^Hostname=.*|Hostname=Zabbix server|; s|^ServerActive=|# ServerActive=|' /etc/zabbix/zabbix_agent2.conf
# Acepta al server desde el host y desde la red de Docker, pone el nombre del host y deja el modo pasivo
sudo systemctl enable zabbix-agent2 && sudo systemctl restart zabbix-agent2
# Reinicia el agente para que lea el Server= nuevo y lo deja activado en cada reinicio
systemctl is-active zabbix-agent2
# Tiene que responder active
sudo tail -n 3 /var/log/zabbix/zabbix_agent2.log
# No tiene que salir ningún "rejected" nuevo después del reinicio
```

El paquete arranca el agente al instalarlo con `Server=127.0.0.1`. Por eso uso `restart` y no `enable --now`. Este último no toca un servicio que ya está en marcha y el agente seguiría con la configuración vieja.

Pongo la red entera de Docker y no la IP del contenedor para no depender de la que le toque. En el frontend abro **Data collection > Hosts > Zabbix server** y compruebo que esté **Enabled**. En la interfaz del agente cambio la **IP address** de `127.0.0.1` a `192.168.60.62` porque esa es la VM vista desde el contenedor, y dejo el puerto `10050`. En **Monitoring > Hosts** la columna **Availability** acaba con el icono **ZBX** en verde al cabo de uno o dos minutos.

### Desde qué IP llega

Para saber qué IP usa el server miro la red de Docker y sus contenedores:

```bash
docker network inspect zbx-net --format '{{range .Containers}}{{.Name}} {{.IPv4Address}}{{"\n"}}{{end}}'
# Tiene que salir zabbix-server con una IP de 192.168.61.0/24
```

Al agente de esta VM llega con esa IP del contenedor. Un paquete de un contenedor a una dirección de su propio anfitrión no sale de la máquina y Docker no le cambia el origen. Hacia otra VM sí lo cambia: Docker hace NAT y el paquete sale con la IP de `vm-ubu-zbx` en `192.168.60.0/24`. Por eso los agentes de las otras dos VM aceptan solo `192.168.60.62`.

![Con qué IP llega el server al agente de cada VM y qué lleva Server= en cada caso](../img/comparativa-origen-agente.svg)

> ***Diagrama 02:*** al agente de la propia VM el server llega con una IP de la red de Docker y a los de las otras dos con la IP de `vm-ubu-zbx`. Por eso `Server=` cambia de una VM a otra.

## Agente de vm-ubu-app

Instalo el agente con los comandos de arriba y lo configuro. Añado también el usuario `zabbix` al grupo `docker` porque el plugin de Docker del agente lee el socket de Docker con ese usuario:

```bash
sudo sed -i -E 's|^Server=.*|Server=192.168.60.62|; s|^Hostname=.*|Hostname=vm-ubu-app|; s|^ServerActive=|# ServerActive=|' /etc/zabbix/zabbix_agent2.conf
# Acepta solo al server, pone el nombre del host y deja el modo pasivo
sudo usermod -aG docker zabbix
# El plugin de Docker lee /var/run/docker.sock con el usuario zabbix
sudo systemctl enable zabbix-agent2 && sudo systemctl restart zabbix-agent2
# Reinicia el agente para que lea la configuración y el grupo nuevo
```

Desde `vm-ubu-zbx` compruebo que el puerto responde:

```bash
nc -zv 192.168.60.60 10050
# Tiene que decir succeeded: el server llega al agente de vm-ubu-app
```

En el frontend abro **Data collection > Hosts > Create host** y relleno:

| Campo | Valor |
|---|---|
| **Host name** | `vm-ubu-app` |
| **Templates** | `Linux by Zabbix agent` y `Docker by Zabbix agent 2` |
| **Host groups** | `Linux servers` |
| **Interfaces > Add > Agent** | **IP address** `192.168.60.60` y **Port** `10050` |

Pongo las dos plantillas porque la primera lee la CPU, la RAM y el disco y la segunda lee Docker. Antes de dar nada por bueno miro **Monitoring > Latest data** del host y compruebo que salen datos de las dos.

## Agente de vm-ubu-pgsql

Instalo el agente con los comandos de arriba y lo configuro igual que el anterior con su nombre. El plugin de PostgreSQL de Agent 2 va en un paquete aparte y sin él la plantilla da **Unsupported item key**:

```bash
sudo sed -i -E 's|^Server=.*|Server=192.168.60.62|; s|^Hostname=.*|Hostname=vm-ubu-pgsql|; s|^ServerActive=|# ServerActive=|' /etc/zabbix/zabbix_agent2.conf
# Acepta solo al server, pone el nombre del host y deja el modo pasivo
sudo apt install -y zabbix-agent2-plugin-postgresql
# Plugin cargable que lee las estadísticas de PostgreSQL
```

El plugin entra en PostgreSQL con `zbx_monitor`, un usuario propio de solo lectura de estadísticas. Lo creo con el rol `pg_monitor` que trae PostgreSQL para eso:

```bash
sudo -u postgres psql -c "CREATE ROLE zbx_monitor LOGIN;"
# Crea el usuario sin contraseña todavía
sudo -u postgres psql -c "GRANT pg_monitor TO zbx_monitor;"
# Le da permiso de lectura sobre las estadísticas y nada más
sudo -u postgres psql -c "\password zbx_monitor"
# Pide la contraseña sin dejarla en el historial: escribo la de ZBX_MONITOR_PASSWORD del .env
```

Abro el puerto del agente solo para el server y arranco el agente:

```bash
sudo ufw allow from 192.168.60.62 to any port 10050 proto tcp
# El 10050 solo se abre a vm-ubu-zbx
sudo systemctl enable zabbix-agent2 && sudo systemctl restart zabbix-agent2
# Reinicia el agente con el plugin y la configuración nuevos
```

Pruebo desde `vm-ubu-zbx` que el cortafuegos deja pasar al server:

```bash
nc -zv 192.168.60.61 10050
# Tiene que decir succeeded: ufw deja entrar al server
```

Creo el host en **Data collection > Hosts > Create host**:

| Campo | Valor |
|---|---|
| **Host name** | `vm-ubu-pgsql` |
| **Templates** | `Linux by Zabbix agent` y `PostgreSQL by Zabbix agent 2` |
| **Host groups** | `Linux servers` |
| **Interfaces > Add > Agent** | **IP address** `192.168.60.61` y **Port** `10050` |
| **Macros** | `{$PG.USER}` = `zbx_monitor` y `{$PG.PASSWORD}` de tipo **Secret text** con su contraseña |

Los nombres de las macros los miro antes en la pestaña **Macros** de la plantilla `PostgreSQL by Zabbix agent 2` para usar los de esta versión. La contraseña va como **Secret text** para que el frontend no la enseñe después. En **Monitoring > Latest data** del host compruebo que salen datos de PostgreSQL y no *Unsupported item key*.

Siguiente: [PASO 5: Crear triggers y dashboard](05-crear-triggers-dashboard.md)
