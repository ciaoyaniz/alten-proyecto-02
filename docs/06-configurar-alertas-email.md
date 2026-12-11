# PASO 6: Configurar alertas por email

Este paso lo hago en mi cuenta de Google y en el frontend de Zabbix.

## Contraseña de aplicación de Gmail

Zabbix va a mandar los correos por `smtp.gmail.com` y para eso necesita una **contraseña de aplicación**. Es una clave de 16 caracteres que Google genera solo para un programa y así la contraseña real de mi cuenta no sale nunca de Google. Gmail no acepta la contraseña normal por SMTP cuando la cuenta tiene verificación en dos pasos, así que esta es la única que sirve. Esto lo hago yo en mi cuenta porque depende de ella y hace falta tener activada la verificación en dos pasos. En **Cuenta de Google > Seguridad > Verificación en dos pasos > Contraseñas de aplicación** creo una con el nombre `zabbix` y la copio sin espacios, porque Google solo la enseña una vez.

## El media type Email

En **Alerts > Media types** abro `Email` y relleno estos campos:

| Campo | Valor |
|---|---|
| **SMTP server** | `smtp.gmail.com` |
| **SMTP server port** | `587` |
| **Email** | `mi_correo@gmail.com` |
| **Connection security** | **STARTTLS** |
| **Authentication** | **Username and password** |
| **Username** | `mi_correo@gmail.com` |
| **Password** | la contraseña de aplicación |

El puerto `587` con STARTTLS es el que usa Gmail para clientes que autentican. La contraseña la escribo en el formulario y nunca en un comando ni en un archivo. Con **Test** en la fila del media type mando un correo de prueba a mi dirección.

## El email del usuario Admin

El aviso necesita un destinatario. En **Users > Users > Admin > Media > Add** pongo:

| Campo | Valor |
|---|---|
| **Type** | `Email` |
| **Send to** | `mi_correo@gmail.com` |
| **When active** | `1-7,00:00-24:00` |
| **Use if severity** | todas marcadas |

## El mensaje del aviso

El texto del correo lo guardo como archivo para poder repetirlo. Copio [mensaje-aviso.txt](../solucion/alertas/mensaje-aviso.txt) a `~/alten-proyecto-02/alertas/` y lo abro con `code`. No lleva pie porque se pega tal cual en el frontend. La primera parte es el asunto y la segunda el mensaje, y usan las macros de Zabbix 7.4:

- `{EVENT.NAME}` y `{EVENT.SEVERITY}` dicen qué problema es y su severidad.
- `{HOST.NAME}` y `{HOST.IP}` dicen en qué máquina.
- `{EVENT.DATE}`, `{EVENT.TIME}` y `{EVENT.ID}` dicen cuándo y qué evento es.
- `{TRIGGER.URL}` es el enlace a la guía y sale vacío hasta el PASO 9.

## La action

En **Alerts > Actions > Trigger actions > Create action**:

- **Name**: `Aviso por email`.
- **Conditions**: `Trigger severity` *is greater than or equals* `Average`.

En **Operations > Add** pongo:

| Campo | Valor |
|---|---|
| **Send to users** | `Admin` |
| **Send only to** | `Email` |
| **Custom message** | marcado, con el asunto y el mensaje de [mensaje-aviso.txt](../solucion/alertas/mensaje-aviso.txt) |

Pongo la condición en *Average* o superior porque los tres triggers del PASO 5 tienen esa severidad y no quiero correos de los problemas informativos.

## Comprobar el aviso

Lanzo `bash scripts/carga.sh cpu` y espero el correo. Después miro **Reports > Action log**: tiene que salir la action con el estado **Sent** y en el correo las macros ya sustituidas, sin llaves.

Siguiente: [PASO 7: Preparar Jira Cloud](07-preparar-jira-cloud.md)
