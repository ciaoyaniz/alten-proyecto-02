# PASO 8: Integrar Zabbix con Jira

Este paso lo hago en `vm-ubu-zbx` y en el frontend de Zabbix.

## El script del webhook

> [!info] Cómo funciona un webhook de Zabbix
> Un media type de tipo **Webhook** es un script en JavaScript que ejecuta el propio server de Zabbix, no el navegador ni una VM. Zabbix sustituye las macros de cada parámetro por los datos del evento y se los pasa al script como un JSON en la variable `value`. El script llama a la API con el objeto `HttpRequest`. Si termina con un `return` el envío figura como correcto en **Reports > Action log** y si lanza un `throw` figura como fallido con el texto del error.

El script lo escribo como archivo para poder repetirlo y después lo pego en el frontend. Copio [jira-webhook.js](../solucion/webhook/jira-webhook.js) a `~/alten-proyecto-02/webhook/`. Hace tres cosas:

- Lee los parámetros de `value` y comprueba que no falten la dirección, el usuario ni el token.
- Monta la cabecera **Basic** con el correo y el token, igual que en la prueba con `curl` del PASO 7.
- Manda el ticket a `/rest/api/2/issue` y da por bueno solo el código `201`.

## El token como macro secreta

El script no lleva el token. Le llega como parámetro y su valor sale de una macro. En **Administration > Macros** creo la macro global `{$JIRA.TOKEN}` con el tipo **Secret text** y le pego el token. Con ese tipo el frontend no vuelve a enseñar el valor y Zabbix lo guarda aparte de las macros normales.

## El media type Webhook

En **Alerts > Media types > Create media type** pongo:

| Campo | Valor |
|---|---|
| **Name** | `Jira lab` |
| **Type** | **Webhook** |
| **Timeout** | `30s` |
| **Script** | el contenido de [jira-webhook.js](../solucion/webhook/jira-webhook.js), abierto con `code webhook/jira-webhook.js` |

Los parámetros son estos:

| Parámetro | Valor |
|---|---|
| `jira_url` | la dirección de mi sitio de Atlassian, sin barra final |
| `jira_user` | el correo de mi cuenta de Atlassian |
| `jira_token` | `{$JIRA.TOKEN}` |
| `project` | `ZBX` |
| `issue_type` | `Tarea` |
| `summary` | `[{EVENT.SEVERITY}] {EVENT.NAME}` |
| `description` | las líneas de abajo, una por línea |

El valor de `issue_type` es el mismo que `JIRA_ISSUETYPE` de [jira.env](../solucion/jira.env) porque la API compara el nombre tal cual. La descripción lleva las mismas macros que el correo del PASO 6:

- `Problema: {EVENT.NAME}`
- `Host: {HOST.NAME} ({HOST.IP})`
- `Severidad: {EVENT.SEVERITY}`
- `Inicio: {EVENT.DATE} {EVENT.TIME}`
- `ID del evento: {EVENT.ID}`
- `Guía de resolución: {TRIGGER.URL}`

En lugar de rellenar el formulario a mano puedo importar [importar-jira-lab.yaml](../solucion/webhook/importar-jira-lab.yaml) con **Alerts > Media types > Import**. Trae el script y los parámetros, y después solo cambio `jira_url` y `jira_user` por los míos.

Antes de guardar pulso **Test** en el media type con valores de ejemplo para el evento. Si todo va bien aparece un ticket nuevo en el tablero.

## El usuario y la action

Para que Zabbix mande por este media type, `Admin` necesita un medio de ese tipo. En **Users > Users > Admin > Media > Add** pongo **Type** `Jira lab` y como **Send to** `ZBX`. El webhook no usa ese campo pero no puede quedar vacío.

Creo la action en **Alerts > Actions > Trigger actions > Create action**:

- **Name**: `Ticket en Jira`.
- **Conditions**: `Trigger severity` *is greater than or equals* `Average`.

En **Operations > Add** envío el mensaje al usuario `Admin` solo por `Jira lab`. No pongo operaciones de recuperación. Así cada problema crea un único ticket y cuando se resuelve no se abre otro.

## Probar de extremo a extremo

Lanzo `bash scripts/carga.sh cpu` y espero. Tiene que pasar todo esto:

- En **Monitoring > Problems** se abre `CPU alta`.
- En **Reports > Action log** salen las dos actions, `Aviso por email` y `Ticket en Jira`, las dos como **Sent**.
- En el tablero de Jira hay un único ticket nuevo con los datos del evento. La línea de la guía sale vacía hasta el PASO 9.

Siguiente: [PASO 9: Integrar Confluence](09-integrar-confluence.md)
