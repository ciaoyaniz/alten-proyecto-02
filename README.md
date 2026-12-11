# Proyecto 02: Zabbix, Jira y Confluence

Monitorización y gestión de incidencias. Zabbix vigila las máquinas del laboratorio, avisa por correo cuando salta un trigger y crea un ticket en Jira Cloud que enlaza a su guía de Confluence. Es la segunda parte del proyecto integrador **La red de una pequeña empresa** del curso de ASIR de ALTEN, montado en VMware Workstation sobre la red solo anfitrión `192.168.60.0/24`.

![Arquitectura del proyecto 02](img/arquitectura.svg)

## Máquinas

| Máquina | IP | Función |
|---|---|---|
| `vm-ubu-zbx` | `192.168.60.62` | Ubuntu Server con Zabbix en Docker Compose |
| `vm-ubu-app` | `192.168.60.60` | Máquina del proyecto 01 con Zabbix Agent 2 |
| `vm-ubu-pgsql` | `192.168.60.61` | Máquina del proyecto 01 con Zabbix Agent 2 |

## Pasos

0. [Enunciado](docs/00-enunciado.md)
1. [Preparar el entorno](docs/01-preparar-entorno.md)
2. [Instalar Docker](docs/02-instalar-docker.md)
3. [Desplegar Zabbix con Compose](docs/03-desplegar-zabbix-compose.md)
4. [Instalar Zabbix Agent 2](docs/04-instalar-zabbix-agent2.md)
5. [Crear triggers y dashboard](docs/05-crear-triggers-dashboard.md)
6. [Configurar alertas por email](docs/06-configurar-alertas-email.md)
7. [Preparar Jira Cloud](docs/07-preparar-jira-cloud.md)
8. [Integrar Zabbix con Jira](docs/08-integrar-zabbix-jira.md)
9. [Integrar Confluence](docs/09-integrar-confluence.md)
10. [Comprobar el proyecto](docs/10-comprobar-proyecto.md)

## Estructura

| Carpeta | Contenido |
|---|---|
| `docs/` | El enunciado y un documento por paso |
| `img/` | Los diagramas |
| `solucion/` | Todos los archivos que se copian a las máquinas, explicados en su [README](solucion/README.md) |

## Antes de montarlo

Los archivos de `solucion/` llevan marcadores en lugar de datos privados. Los cambio por los míos antes de usarlos:

| Marcador | Dónde | Qué va |
|---|---|---|
| `MI-CLAVE-MYSQL-ROOT`, `MI-CLAVE-MYSQL-ZABBIX` y `MI-CLAVE-ZBX-MONITOR` | `.env` | Las contraseñas de MySQL y del usuario `zbx_monitor` |
| `MI-SITIO` | `jira.env` | El nombre de mi sitio de Atlassian |
| `PEGA-AQUI-EL-TOKEN-DE-ATLASSIAN` | `jira.env` | Mi token de Atlassian |
| `mi_correo@gmail.com` | `jira.env`, el webhook y el [PASO 6](docs/06-configurar-alertas-email.md) | Mi correo |
