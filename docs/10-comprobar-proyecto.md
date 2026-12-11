# PASO 10: Comprobar el proyecto

Este paso lo hago en `vm-ubu-zbx` y en el frontend de Zabbix. Reviso dónde está cada secreto y cierro el proyecto con la comprobación final: los contenedores, el reinicio de la VM y un último problema provocado que tiene que llegar por correo, a Jira y con su guía de Confluence.

## Dónde están los secretos

Ninguna contraseña ni token va en el Compose, en el script del webhook ni en las capturas. Cada secreto está en un sitio concreto:

![Dónde está guardado cada secreto: en un archivo con permiso 600, en una macro secreta o en el media type](../img/tabla-secretos.svg)

> ***Diagrama 04:*** los secretos de MySQL están solo en el [.env](../solucion/.env) de `vm-ubu-zbx`, el token de Jira en una macro secreta y la contraseña de Gmail en el media type.

## Comprobación final

Compruebo desde `vm-ubu-zbx`, en la carpeta de trabajo, los contenedores, MySQL, el permiso del [.env](../solucion/.env), los puertos y que la contraseña por defecto de `Admin` ya no entra. Lo puedo hacer de dos formas.

### Opción 1 · A mano

Miro los contenedores, el permiso del [.env](../solucion/.env) y los puertos del frontend, del server y de los tres agentes:

```bash
docker compose ps
# Tienen que salir los tres Up y zabbix-mysql como healthy
stat -c '%a' .env
# Tiene que salir 600
curl -fsS -o /dev/null http://localhost:8080/ && echo OK
# Tiene que salir OK: el frontend responde en el 8080
nc -zv localhost 10051
# Tiene que decir succeeded: el server escucha en el 10051
nc -zv 192.168.60.62 10050 && nc -zv 192.168.60.60 10050 && nc -zv 192.168.60.61 10050
# Tiene que decir succeeded tres veces: los tres agentes responden
```

La contraseña por defecto de `Admin` ya la comprobé en el PASO 3 al cerrar sesión y probar `zabbix`.

### Opción 2 · Con el script

Copio [comprobar.sh](../solucion/scripts/comprobar.sh) a `~/alten-proyecto-02/scripts/` y lo lanzo. Hace las mismas comprobaciones y además prueba por la API que `zabbix` ya no entra como `Admin`:

```bash
bash scripts/comprobar.sh
# Tiene que acabar con "Todo correcto" y código de salida 0
```

### Resiliencia

Reinicio la VM y compruebo que todo vuelve solo. Los contenedores tienen `restart: unless-stopped` y los agentes están activados en el arranque:

```bash
sudo reboot
# Reinicia vm-ubu-zbx
docker compose ps
# Tras volver a conectar tienen que salir los tres contenedores Up sin tocar nada
```

En el frontend los tres hosts vuelven a tener el icono **ZBX** en verde en un par de minutos.

### Resultado final

Lanzo una última vez `bash scripts/carga.sh cpu`. Tiene que llegar un correo y crearse un único ticket de Jira con los datos del evento y el enlace a `Guía: CPU alta`. Cuando la carga termina el problema pasa a *RESOLVED*. Las dos VM del proyecto 1 siguen con su aplicación y ahora están vigiladas, y este mismo Zabbix queda listo para el proyecto 3.

### Documentación

La Tarea 10 de la consigna pide dejar por escrito lo hecho. Está en los diez archivos de `docs/`, y los diagramas explican la arquitectura y los puntos difíciles.

### Archivos de la solución

Copio [README.md](../solucion/README.md) a `~/alten-proyecto-02/`. Es el índice de todos los archivos y dice a qué paso pertenece cada uno.

### Criterios de aceptación

| Criterio del enunciado | Cómo lo comprobé |
|---|---|
| Los tres contenedores en ejecución y MySQL `healthy` | `docker compose ps` y [comprobar.sh](../solucion/scripts/comprobar.sh) (PASO 3) |
| La contraseña por defecto de `Admin` ya no funciona | [comprobar.sh](../solucion/scripts/comprobar.sh) y cerrar sesión e intentar `zabbix` (PASO 3) |
| `Zabbix server` con el icono ZBX en verde | **Monitoring > Hosts**, columna **Availability** (PASO 4) |
| `vm-ubu-app` y `vm-ubu-pgsql` con el icono ZBX en verde | **Monitoring > Hosts** y `nc -zv` al `10050` (PASO 4) |
| Cada carga abre su problema y pasa a *RESOLVED* | **Monitoring > Problems** con [carga.sh](../solucion/scripts/carga.sh) (PASO 5) |
| Llega un email por cada problema *Average* o superior | Correo recibido y **Reports > Action log** (PASO 6) |
| Ticket en Jira con los datos y la guía correcta | Tablero de Jira tras cada carga (PASOS 8 y 9) |
| El token de Jira es una macro *Secret text* | **Administration > Macros**, `{$JIRA.TOKEN}` (PASO 8) |
| Ninguna contraseña ni token en archivos ni capturas | [.env](../solucion/.env) y [jira.env](../solucion/jira.env) con `chmod 600` y diagrama de secretos (PASO 9) |
