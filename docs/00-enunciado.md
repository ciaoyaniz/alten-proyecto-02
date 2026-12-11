# Práctica: Monitorización y gestión de incidencias con Zabbix, Jira y Confluence

## 1. Contexto

Un equipo de operaciones necesita que los problemas de sus servidores se conviertan automáticamente en incidencias gestionables, y que quien las atienda tenga a mano el procedimiento para resolverlas. En esta práctica se construye esa cadena completa: **detectar → avisar → abrir ticket → enlazar la solución**, sin intervención manual.

Esta práctica es la **segunda de tres partes** del proyecto integrador **"La red de una pequeña empresa"**. Parte de la red `192.168.60.0/24` y de las máquinas del proyecto 1 (`vm-ubu-app` con la aplicación y `vm-ubu-pgsql` con PostgreSQL 18), y estas siguen funcionando y pasan a estar vigiladas. El Zabbix que se monta aquí es el mismo que el proyecto 3 usa para vigilar el dominio de Windows.

Se monta Zabbix en una máquina virtual nueva (`vm-ubu-zbx`) con Docker Compose, se conecta con un agente en cada VM Linux, se definen triggers y se estresa la máquina para comprobarlos. Después se avisa por email, se crea el ticket en Jira Cloud con un webhook y cada ticket enlaza a una guía de Confluence. El proyecto final es la cadena completa funcionando: al estresar la CPU se recibe el aviso y se crea un único ticket con su guía.

## 2. Objetivos de aprendizaje

Al finalizar la práctica, la persona será capaz de:

1. Desplegar un servicio de varios contenedores con Docker Compose de forma reproducible.
2. Instalar y configurar Zabbix Agent 2 y conectarlo con un server que corre en un contenedor.
3. Diseñar triggers, dashboards y pruebas de carga para validar la monitorización.
4. Configurar notificaciones por email con Gmail.
5. Integrar Zabbix con Jira Cloud mediante un webhook y la API REST.
6. Usar Confluence como base de conocimiento enlazada a las incidencias.
7. Gestionar credenciales y tokens sin exponerlos.

## 3. Componentes del proyecto

La práctica añade **una máquina virtual nueva**, `vm-ubu-zbx`, a las dos del proyecto 1.

![Arquitectura del laboratorio: el navegador del PC entra al frontend de vm-ubu-zbx por el 8080 y el server consulta a los agentes de las tres VM Linux, avisa por Gmail y abre el ticket en Jira con su guía de Confluence](../img/arquitectura.svg)

> ***Diagrama 01:*** todo sale del server de Zabbix en `vm-ubu-zbx`. Pregunta a los tres agentes por el `10050` y cuando hay un problema manda el correo por Gmail y abre el ticket en Jira con el enlace a su guía de Confluence.

| Elemento | Función |
|---|---|
| PC con Windows (`192.168.60.1`) | VMware Workstation, VS Code con Remote - SSH y el navegador desde el que se entra al frontend de Zabbix |
| `vm-ubu-zbx` (`192.168.60.62`) | Ubuntu Server 24.04.3 con Docker y Compose. 3 GB RAM · 1 vCPU · 25 GB |
| MySQL, Zabbix server y frontend | Contenedores Docker en `vm-ubu-zbx` (`zabbix-mysql`, `zabbix-server` y `zabbix-web`) en la red de Docker `zbx-net` (`192.168.61.0/24`). El frontend escucha en el `8080` |
| Zabbix Agent 2 | Instalado en `vm-ubu-zbx`, `vm-ubu-app` y `vm-ubu-pgsql`, fuera de Docker. Lee la CPU, la RAM y el disco de cada VM, Docker en `vm-ubu-app` y, en `vm-ubu-pgsql`, PostgreSQL con el plugin aparte y el usuario `zbx_monitor` |
| `vm-ubu-app` (`192.168.60.60`) y `vm-ubu-pgsql` (`192.168.60.61`) | Las máquinas del proyecto 1. Siguen con su aplicación y su base de datos, y ahora llevan Zabbix Agent 2 y son hosts vigilados |
| Jira y Confluence | Servicios en la nube de Atlassian (plan gratuito) con el proyecto `ZBX` y el espacio `OPS` |
| Gmail | Servicio de correo (gratuito) por el que salen los avisos, en `smtp.gmail.com:587` |

- **Red**: cada VM tiene el Adaptador 1 en NAT (`ens33`, VMnet8, con la IP que da el DHCP de VMware) para salir a Internet y el Adaptador 2 en Sólo host (`ens34`, VMnet1) con su IP fija. El usuario de trabajo es `ciaoyaniz` en las tres VM.
- **Puertos**: el frontend escucha en el `8080` y el server en el `10051`. Los agentes escuchan en el `10050` y en `vm-ubu-pgsql` `ufw` solo lo abre a `192.168.60.62`. SSH está en el `22` de las tres VM.
- **Carpeta de trabajo**: cada VM tiene `~/alten-proyecto-02` con solo los archivos que usa, copiados desde `solucion/`. La de `vm-ubu-zbx` es la completa y las contraseñas solo están ahí.

### Versiones

| Componente | Versión | Dónde |
|---|---|---|
| Ubuntu Server | 24.04.3 | Las tres VM Linux |
| Docker Engine | 29.9.2 | `vm-ubu-zbx` |
| Docker Compose | 5.6.1 | `vm-ubu-zbx` |
| MySQL | 8.4.13 | Contenedor `zabbix-mysql` |
| Zabbix server y frontend | 7.4.16 | Contenedores `zabbix-server` y `zabbix-web` |
| Zabbix Agent 2 | 7.4.16 | Las tres VM Linux |
| Jira Cloud y Confluence Cloud | Plan gratuito | Atlassian |

## 4. Infraestructura previa

- El proyecto 1 terminado: `vm-ubu-app` (`192.168.60.60`) con la aplicación en Docker y `vm-ubu-pgsql` (`192.168.60.61`) con PostgreSQL 18, las dos en la red `192.168.60.0/24`, con SSH y su par de claves en el PC.
- PC con VMware Workstation y 7 GB de RAM libres (3 GB para `vm-ubu-zbx` y 2 GB para cada VM del proyecto 1).
- ISO de Ubuntu Server 24.04 LTS en `E:\Sistemas Operativos`.
- Visual Studio Code con la extensión Remote - SSH.
- Cuenta gratuita de Atlassian Cloud con Jira y Confluence.
- Cuenta de Gmail con verificación en dos pasos (para crear contraseñas de aplicación).

## 5. Enunciado

La práctica se divide en diez tareas que se hacen en este orden. Cada una prepara lo que necesita la siguiente.

> [!warning] Qué paso cubre cada tarea
> - La Tarea 10 (Documentación) no es un paso de montaje y la cubren los nueve archivos de `docs/` junto con la comprobación final del último. Por eso hay nueve pasos y no diez.
> - La Tarea 6.2 (Postfix como relay) es una alternativa y no se monta. El PASO 6 usa Gmail directamente.
> - La Tarea 8.3 pide probar de extremo a extremo antes de que la Tarea 9 cree las guías. En el PASO 8 el ticket sale sin enlace y en el PASO 9 pasa a llevar el de su guía.

### Tarea 1 · Preparación del entorno

**Objetivo:** tener la máquina virtual de Zabbix lista y accesible por la red del laboratorio.

1. Crear la VM `vm-ubu-zbx` con Ubuntu Server 24.04 LTS: 3 GB de RAM, 1 vCPU, 25 GB de disco y dos adaptadores de red (NAT para Internet y Sólo host, VMnet1, para la red `192.168.60.0/24`).
2. Crear un usuario de trabajo (no root) y activar OpenSSH.
3. Fijar la IP `192.168.60.62` con Netplan y actualizar el sistema.

### Tarea 2 · Docker

**Objetivo:** tener Docker listo para usarlo sin `sudo`.

1. Instalar Docker Engine y el plugin `docker compose` desde el repositorio oficial.
2. Añadir el usuario al grupo `docker`.
3. Validar con `docker run hello-world`.

### Tarea 3 · Zabbix con Docker Compose

**Objetivo:** tener Zabbix en marcha con sus credenciales fuera del código.

1. Levantar MySQL 8.4, Zabbix Server 7.4 y el frontend web con un [docker-compose.yml](../solucion/docker-compose.yml).
2. Sacar las credenciales a un archivo [.env](../solucion/.env) protegido.
3. Iniciar sesión por primera vez y cambiar la contraseña de `Admin`.

### Tarea 4 · Zabbix Agent 2

**Objetivo:** que el server de Zabbix reciba datos de las tres VM Linux del laboratorio.

1. Instalar Zabbix Agent 2 en la propia VM y conectarlo con el server que corre en Docker.
2. Conseguir que el host `Zabbix server` aparezca disponible (icono ZBX en verde).
3. Investigar desde qué IP llega el server (dentro de un contenedor) al agente (en el host).
4. Instalar Zabbix Agent 2 en `vm-ubu-app` y `vm-ubu-pgsql` y darlas de alta como hosts, con el icono ZBX en verde.

### Tarea 5 · Triggers, dashboard y pruebas de carga

**Objetivo:** comprobar que la monitorización detecta los problemas y se recupera.

1. Crear tres triggers: CPU alta, RAM disponible baja y disco saturado (iowait).
2. Añadir al dashboard un widget gráfico para cada uno.
3. Provocar cada problema con `stress-ng` y comprobar que salta el trigger y que se recupera.

### Tarea 6 · Alertas por email

**Objetivo:** recibir un correo por cada problema importante.

1. Configurar el media type Email con Gmail usando una contraseña de aplicación.
2. Alternativa: Postfix en la VM como relay autenticado hacia Gmail.
3. Asociar el email al usuario `Admin` y crear una action a partir de severidad *Average*.

### Tarea 7 · Jira Cloud

**Objetivo:** tener el proyecto de Jira y su acceso por API.

1. Crear un proyecto Kanban y un token de API.
2. Crear un ticket manual para entender los campos.

### Tarea 8 · Integración Zabbix → Jira

**Objetivo:** que cada problema cree su ticket sin intervención.

1. Crear un media type de tipo Webhook con un script en JavaScript que llame a la API REST de Jira.
2. Guardar el token como macro secreta, nunca escrito en el script.
3. Crear una action que genere el ticket automáticamente y probarla de extremo a extremo.

### Tarea 9 · Integración con Confluence

**Objetivo:** que quien atienda el ticket tenga la guía para resolverlo.

1. Crear un espacio y una guía de resolución por cada tipo de problema (CPU, RAM, disco).
2. Hacer que cada ticket de Jira incluya el enlace a la guía que le corresponde.

### Tarea 10 · Documentación

**Objetivo:** dejar por escrito todo lo hecho.

Documentar los pasos realizados, los problemas encontrados y cómo se resolvieron.

### Proyecto final: «Del problema al ticket con su guía»

**Objetivo:** dejar montada la segunda parte de la red del proyecto integrador.

La entrega final reúne:

1. `vm-ubu-zbx` con Zabbix 7.4 en Docker Compose y las credenciales fuera del código.
2. Las tres VM Linux del laboratorio vigiladas por su agente.
3. Triggers, dashboard y pruebas de carga que los hacen saltar.
4. La cadena de avisos: correo, ticket de Jira y guía de Confluence.

## 6. Entregables

| Entregable | Descripción |
|---|---|
| `docs/00-enunciado.md` | Este enunciado con la arquitectura |
| `docs/01-preparar-entorno.md` a `docs/10-comprobar-proyecto.md` | Un archivo por paso con lo realizado. El último es la comprobación final |
| `img/` | Los diagramas SVG de la arquitectura y de algunos pasos |
| `solucion/` (archivos de `alten-proyecto-02`) | [docker-compose.yml](../solucion/docker-compose.yml), [.env](../solucion/.env), el script que instala Docker, la prueba de carga, la plantilla de los avisos, los datos de la API de Jira en [jira.env](../solucion/jira.env), el script del webhook, las guías de Confluence, el script de comprobación y el [README.md](../solucion/README.md) |
| `solucion/sistema/` | Copia de los archivos del sistema que se documentan: el Netplan de `vm-ubu-zbx` y el [config](../solucion/sistema/config) de SSH del PC |

La entrega es individual.

## 7. Criterios de aceptación

- [ ] Los tres contenedores están en ejecución y MySQL aparece como `healthy`.
- [ ] La contraseña por defecto de `Admin` ya no funciona.
- [ ] El host `Zabbix server` tiene el icono ZBX en verde.
- [ ] Los hosts `vm-ubu-app` y `vm-ubu-pgsql` tienen el icono ZBX en verde.
- [ ] Cada prueba de carga abre su problema y este pasa a *RESOLVED* al terminar.
- [ ] Llega un email por cada problema de severidad *Average* o superior.
- [ ] Se crea un ticket en Jira con los datos del evento y el enlace a la guía correcta.
- [ ] El token de Jira está guardado como macro *Secret text*.
- [ ] Ninguna contraseña ni token aparece en los archivos ni en las capturas.

**Resultado final esperado:** al estresar la CPU de la VM, Zabbix detecta el problema, avisa por email y crea un único ticket en Jira con los datos del evento y el enlace a la guía de Confluence que explica cómo resolverlo. Las máquinas del proyecto 1 quedan vigiladas y el mismo Zabbix queda listo para el proyecto 3.

## 8. Normas

- No copiar y pegar sin entender: la idea es investigar y probar.
- No exponer nunca contraseñas ni tokens, ni en el código ni en las capturas. Si uno se expone, se revoca.
- Las credenciales viven en [.env](../solucion/.env) o en macros secretas de Zabbix.
- Las direcciones IP y los nombres de las máquinas son los del proyecto 1 y los de la tabla de arquitectura.

## 9. Recursos

- [Zabbix 7.4 · Instalación con contenedores](https://www.zabbix.com/documentation/7.4/en/manual/installation/containers)
- [Zabbix 7.4 · Media type Webhook](https://www.zabbix.com/documentation/7.4/en/manual/config/notifications/media/webhook)
- [Zabbix 7.4 · Funciones de trigger](https://www.zabbix.com/documentation/7.4/en/manual/appendix/functions)
- [Atlassian · Jira Cloud REST API v2, crear incidencia](https://developer.atlassian.com/cloud/jira/platform/rest/v2/api-group-issues/#api-rest-api-2-issue-post)
- [Atlassian · Tokens de API](https://support.atlassian.com/atlassian-account/docs/manage-api-tokens-for-your-atlassian-account/)
- [Google · Contraseñas de aplicación](https://support.google.com/accounts/answer/185833)
