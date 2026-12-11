# PASO 3: Desplegar Zabbix con Compose

Todo este paso lo hago en `vm-ubu-zbx` y en el navegador del PC.

## Piezas y red de Zabbix

> [!info] Cómo está montado Zabbix
> Zabbix son tres piezas. El **server** es el proceso que pregunta a los agentes, evalúa los triggers y manda los avisos. La **base de datos** de MySQL guarda la configuración y todo el historial. El **frontend** es la web en PHP: lee y escribe en la misma base de datos y solo habla con el server para cosas puntuales. Los agentes pasivos esperan en el `10050` a que el server les pregunte y el server escucha en el `10051` por si algún agente activo le manda datos. En este laboratorio uso solo agentes pasivos, así que el `10051` casi no se usa.

Cada pieza va en su contenedor y las tres comparten la red de Docker `zbx-net` con la subred fija `192.168.61.0/24`. La fijo porque en el PASO 4 el agente de esta misma VM tiene que aceptar al server por esa red y necesito saber cuál es.

## El archivo Compose

Copio [docker-compose.yml](../solucion/docker-compose.yml) a `~/alten-proyecto-02/`. Define los tres servicios y la red. Lo más importante son estas decisiones:

| Parámetro | Valor | Para qué |
|---|---|---|
| Imágenes | `mysql:8.4.13` y `zabbix-*:ubuntu-7.4.16` | Versiones exactas y las dos de Zabbix en la misma rama 7.4 |
| `healthcheck` de MySQL | `mysqladmin ping` | El server y el frontend esperan a que la base responda antes de arrancar |
| `depends_on` | `service_healthy` | Evita que el server arranque antes que MySQL y se quede sin base |
| Puertos | `10051` y `8080` | El del server para los agentes activos y el del frontend para el navegador |
| Red `zbx-net` | `192.168.61.0/24` | Subred fija que necesita el agente del PASO 4 |

## Credenciales en el .env

Las contraseñas no van en el Compose. Copio [.env](../solucion/.env) a `~/alten-proyecto-02/` y lo protejo porque lleva la contraseña de root de MySQL, la base `zabbix`, su usuario con su contraseña y la contraseña del usuario `zbx_monitor` que uso en el PASO 4. Antes de arrancar cambio las contraseñas por otras mías con `code .env`.

```bash
chmod 600 .env
# Solo mi usuario puede leer las contraseñas
docker compose config --quiet
# Valida el Compose y no escribe nada: código de salida 0 si está bien
```

> [!warning] `docker compose config` sin `--quiet` enseña las contraseñas
> El comando sustituye las variables del [.env](../solucion/.env) y escribe el archivo ya resuelto en pantalla, con las contraseñas dentro. Por eso lo valido siempre con `--quiet`.

## Arrancar Zabbix

Levanto los tres contenedores:

```bash
docker compose up -d
# Descarga las imágenes y arranca todo en segundo plano: la primera vez tarda unos minutos
docker compose ps
# Tienen que salir los tres Up y zabbix-mysql como healthy
docker compose images
# Tiene que salir mysql 8.4.13 y las dos imágenes de Zabbix con la etiqueta ubuntu-7.4.16
```

MySQL tarda alrededor de un minuto en estar sano porque crea la base la primera vez. El server arranca después y por eso al principio `zabbix-server` puede aparecer como `Up` unos segundos más tarde que los otros.

## Primer inicio de sesión

Abro en el navegador del PC http://192.168.60.62:8080 y entro con el usuario `Admin` y la contraseña `zabbix` (los valores por defecto de Zabbix). Como las imágenes de Docker ya traen la base preparada no sale el asistente de instalación. Al pie del frontend compruebo que la versión es la 7.4.16.

La contraseña por defecto es pública, así que la cambio ya. En **Users > Users > Admin > Change password** escribo la contraseña actual y la nueva dos veces. Después cierro la sesión y compruebo que `zabbix` ya no entra.

Siguiente: [PASO 4: Instalar Zabbix Agent 2](04-instalar-zabbix-agent2.md)
