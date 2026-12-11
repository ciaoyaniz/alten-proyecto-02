# PASO 2: Instalar Docker

Todo este paso lo hago en `vm-ubu-zbx`.

## Repositorio y versión

Instalo **Docker Engine** y el plugin **Docker Compose** desde el repositorio oficial de Docker y no desde el paquete `docker.io` de Ubuntu. El de Ubuntu va por detrás y no trae el plugin de Compose v2 en la versión que pide el enunciado. Las versiones son Docker 29.9.2 y Compose v5.6.1, y las fijo para que el laboratorio se pueda repetir con lo mismo.

Hay dos formas de instalarlo y las dos dejan el mismo resultado.

### Opción 1 · A mano

Añado la clave y el repositorio de Docker:

```bash
sudo apt-get install -y ca-certificates curl
# Certificados y curl para descargar la clave
sudo install -m 0755 -d /etc/apt/keyrings
# Carpeta estándar de claves de apt, con permisos 755
sudo curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
# -f falla si hay error HTTP, -s no enseña progreso, -S muestra el error y -L sigue redirecciones
sudo chmod a+r /etc/apt/keyrings/docker.asc
# apt corre sin privilegios y necesita poder leer la clave
echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu $(. /etc/os-release && echo "$UBUNTU_CODENAME") stable" | sudo tee /etc/apt/sources.list.d/docker.list > /dev/null
# Crea el archivo del repositorio para esta arquitectura y esta versión de Ubuntu
sudo apt-get update
# Lee el repositorio nuevo
```

El comando del repositorio hace tres cosas:

- `dpkg --print-architecture` pone la arquitectura de la VM (`amd64`).
- `signed-by=...` hace que apt solo acepte paquetes firmados con esa clave.
- `$UBUNTU_CODENAME` es el nombre de la versión de Ubuntu (`noble` en la 24.04).

Miro las versiones que ofrece el repositorio y guardo el nombre completo del paquete que quiero:

```bash
apt-cache madison docker-ce | grep 29.9.2
# Tiene que salir 5:29.9.2-1~ubuntu.24.04~noble en la tercera columna
DOCKER_PKG=$(apt-cache madison docker-ce | awk -v v="29.9.2" '{s = $3; sub(/^[0-9]+:/, "", s)} !hecho && index(s, v "-") == 1 {print $3; hecho = 1}')
# Quita la época 5: para comparar y guarda el nombre completo del paquete con esa versión
COMPOSE_PKG=$(apt-cache madison docker-compose-plugin | awk -v v="5.6.1" '{s = $3; sub(/^[0-9]+:/, "", s)} !hecho && index(s, v "-") == 1 {print $3; hecho = 1}')
# Lo mismo para el plugin de Compose
echo "$DOCKER_PKG $COMPOSE_PKG"
# Tienen que salir las dos cadenas y ninguna vacía
```

Instalo los paquetes en esa versión y los marco como retenidos:

```bash
sudo apt-get install -y "docker-ce=$DOCKER_PKG" "docker-ce-cli=$DOCKER_PKG" containerd.io docker-buildx-plugin "docker-compose-plugin=$COMPOSE_PKG"
# Instala el motor, la CLI, containerd, buildx y Compose en la versión elegida
sudo apt-mark hold docker-ce docker-ce-cli docker-compose-plugin
# Impide que full-upgrade los suba sin que yo lo decida
```

### Opción 2 · Con el script

Hace lo mismo que la opción 1 y para si el repositorio no tiene alguna de las dos versiones. Copio [install-docker.sh](../solucion/scripts/install-docker.sh) a `~/alten-proyecto-02/scripts/` y lo lanzo:

```bash
bash scripts/install-docker.sh
# Instala Docker y Compose en las versiones fijadas y tiene que acabar con "Docker instalado"
```

## Usar Docker sin sudo

> [!info] Cómo se habla con Docker
> Docker tiene un **daemon** (`dockerd`) que corre como root y gestiona los contenedores. El comando `docker` no hace nada por sí solo: le manda los comandos al daemon por un socket de Unix, `/var/run/docker.sock`. Ese socket pertenece al grupo `docker`, así que solo entran root y los usuarios de ese grupo. Por eso hay que añadir a `ciaoyaniz` al grupo. Y como los grupos se cargan al iniciar sesión, la sesión que ya tengo abierta no se entera del cambio.

Añado mi usuario al grupo `docker`:

```bash
sudo usermod -aG docker ciaoyaniz
# -a añade el grupo sin quitar los otros y -G dice cuál
```

Antes de usar `docker` sin `sudo` reconecto VS Code a la VM con **Remote-SSH: Kill VS Code Server on Host...** y vuelvo a conectar. Abrir otra terminal no sirve porque todas cuelgan de la misma sesión SSH y todavía no conocen el grupo. Compruebo el grupo y lanzo el contenedor de prueba:

```bash
id -nG
# Tiene que salir docker entre los grupos
docker run hello-world
# Tiene que imprimir "Hello from Docker!" sin usar sudo
docker --version
# Tiene que enseñar la versión 29.9.2
docker compose version
# Tiene que enseñar v5.6.1
```

Siguiente: [PASO 3: Desplegar Zabbix con Compose](03-desplegar-zabbix-compose.md)
