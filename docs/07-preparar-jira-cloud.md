# PASO 7: Preparar Jira Cloud

Este paso lo hago en Jira y en `vm-ubu-zbx`.

## El proyecto Kanban

Los tickets de Zabbix van a un proyecto propio de Jira para no mezclarlos con otro trabajo. Entro en mi sitio de Atlassian y creo el proyecto con **Projects > Create project** y la plantilla **Kanban**. Como nombre pongo `Zabbix` y como clave `ZBX` porque es la que llevarán los tickets (`ZBX-1`, `ZBX-2`...).

> [!note] Los nombres de Jira cambian con el idioma
> Mi cuenta está en español, así que el tipo de incidencia `Task` se llama `Tarea` y los menús también cambian. El nombre del tipo me importa porque la API lo pide tal cual. En un sitio en inglés sería `Task`.

## El token de API

Para que Zabbix cree tickets necesita identificarse como yo. Lo hace con un **token de API**: una clave que sustituye a mi contraseña de Atlassian solo para la API y que puedo revocar sin cambiarla. Esto lo hago yo en mi cuenta. En **Cuenta de Atlassian > Seguridad > Crear y gestionar tokens de API > Crear token de API** le pongo el nombre `zabbix` y una caducidad, y copio el token porque no se vuelve a enseñar. Lo guardo solo en el archivo del siguiente apartado y en la macro del PASO 8, nunca en capturas.

## Crear un ticket manual

Creo un ticket con **Create** en el tablero y me fijo en los campos que voy a necesitar desde Zabbix:

| Campo de Jira | Valor | Campo de la API |
|---|---|---|
| **Project** | `Zabbix` | `project.key` = `ZBX` |
| **Work type** | `Tarea` | `issuetype.name` |
| **Summary** | el título del ticket | `summary` |
| **Description** | el texto largo | `description` |

## Probar la API con curl

> [!info] Cómo autentica Jira Cloud su API
> La API REST de Jira Cloud no usa el token como un `Bearer`. Pide autenticación **Basic** con el correo de mi cuenta de Atlassian como usuario y el token como contraseña. Si uso solo el token o el usuario equivocado, Jira contesta `401`. La versión 2 de la API acepta la descripción como texto plano y es lo que necesito.

Copio [jira.env](../solucion/jira.env) a `~/alten-proyecto-02/` y lo abro con `code`. Cambio la dirección de mi sitio de Atlassian, mi correo y el token, y compruebo que la clave del proyecto y el nombre del tipo son los míos.

```bash
chmod 600 jira.env
# El token solo lo lee mi usuario
set -a; . ./jira.env; set +a
# Carga las variables del archivo en esta terminal
printf 'user = "%s:%s"\n' "$JIRA_EMAIL" "$JIRA_TOKEN" | curl -sS -K - -H "Accept: application/json" -o /dev/null -w "HTTP %{http_code}\n" "$JIRA_URL/rest/api/2/myself"
# Tiene que responder HTTP 200: el correo y el token son buenos
```

El usuario y el token los paso a `curl` por la entrada estándar con `-K -` y no con `-u` para que no se vean en la lista de procesos. Ahora creo el ticket de prueba:

```bash
CUERPO=$(printf '{"fields":{"project":{"key":"%s"},"summary":"Prueba desde la API","description":"Ticket de prueba creado con curl","issuetype":{"name":"%s"}}}' "$JIRA_PROJECT" "$JIRA_ISSUETYPE")
# Monta el JSON del ticket con la clave del proyecto y el tipo
printf 'user = "%s:%s"\n' "$JIRA_EMAIL" "$JIRA_TOKEN" | curl -sS -K - -X POST -H "Content-Type: application/json" -d "$CUERPO" -w "\nHTTP %{http_code}\n" "$JIRA_URL/rest/api/2/issue"
# Tiene que responder HTTP 201 con la clave del ticket nuevo, por ejemplo ZBX-2
```

El segundo comando hace tres cosas:

- `-X POST` y `-d` mandan el JSON a `/rest/api/2/issue` porque es la ruta que crea incidencias.
- `-H "Content-Type: application/json"` avisa a Jira de que el cuerpo es JSON.
- `-w` escribe al final el código HTTP para ver si salió bien.

Entro en el tablero y veo el ticket nuevo junto al que hice a mano.

Siguiente: [PASO 8: Integrar Zabbix con Jira](08-integrar-zabbix-jira.md)
