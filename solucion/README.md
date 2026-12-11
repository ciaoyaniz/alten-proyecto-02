# alten-proyecto-02: Zabbix, Jira y Confluence

Archivos de la solución del proyecto 2. La carpeta de trabajo `~/alten-proyecto-02` de `vm-ubu-zbx` lleva todos.

## Qué hay en la solución

| Archivo | Qué es | Paso |
|---|---|---|
| `scripts/install-docker.sh` | Instala Docker 29.9.2 y Compose 5.6.1 | 2 |
| `docker-compose.yml` | MySQL 8.4.13, Zabbix server 7.4.16 y frontend en la red `zbx-net` | 3 |
| `.env` | Contraseñas de MySQL y de `zbx_monitor`, con permiso 600 | 3 |
| `scripts/carga.sh` | Prueba de carga de CPU, RAM o disco con `stress-ng` | 5 |
| `scripts/crear-dashboards.ps1` | Crea los dashboards `LAB` con la API de Zabbix. Se lanza desde el PC | 5 |
| `alertas/mensaje-aviso.txt` | Asunto y mensaje de los avisos por email | 6 |
| `jira.env` | Datos de la API de Jira, con permiso 600 | 7 |
| `webhook/jira-webhook.js` | Script del media type Webhook de Jira | 8 |
| `webhook/importar-jira-lab.yaml` | El media type `Jira lab` listo para importar en Zabbix 7.4 | 8 |
| `confluence/guia-cpu.md` | Guía de resolución de CPU alta | 9 |
| `confluence/guia-ram.md` | Guía de resolución de RAM disponible baja | 9 |
| `confluence/guia-disco.md` | Guía de resolución de disco saturado | 9 |
| `scripts/comprobar.sh` | Comprobación final desde la VM | 10 |

### Archivos del sistema

| Archivo | Qué es | Paso |
|---|---|---|
| `sistema/50-cloud-init.yaml` | Netplan de `vm-ubu-zbx` que genera el instalador, de referencia | 1 |
| `sistema/config` | Bloque `Host vm-ubu-zbx` para el `config` de SSH del PC | 1 |

## Cómo se usa

1. Los scripts se lanzan desde `~/alten-proyecto-02` con `bash scripts/<nombre>.sh`.
2. Los marcadores `MI-SITIO` y `mi_correo@gmail.com` de `jira.env` y de los documentos se sustituyen por los datos de mi cuenta.
3. El orden es el de los documentos de `docs/`.
