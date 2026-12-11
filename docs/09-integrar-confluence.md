# PASO 9: Integrar Confluence

Este paso lo hago en Confluence, en el frontend de Zabbix y en `vm-ubu-zbx`.

## Espacio y guías

Quien atiende un ticket tiene que saber qué hacer sin buscar. Por eso cada tipo de problema tiene una guía en Confluence y el ticket enlaza a la suya. Creo el espacio con **Spaces > Create space**, con el nombre `Operaciones` y la clave `OPS`.

Las tres guías las guardo como archivos para poder repetirlas. Copio [guia-cpu.md](../solucion/confluence/guia-cpu.md), [guia-ram.md](../solucion/confluence/guia-ram.md) y [guia-disco.md](../solucion/confluence/guia-disco.md) a `~/alten-proyecto-02/confluence/`. Cada una tiene el síntoma, cómo comprobarlo, cómo resolverlo y cuándo escalar. No llevan pie porque son Markdown.

En el espacio `OPS` creo una página por guía con **Create**. Como título pongo `Guía: CPU alta`, `Guía: RAM disponible baja` y `Guía: disco saturado`, y pego el texto del archivo correspondiente. Si el editor no convierte el Markdown al pegar, doy el formato a mano con los títulos de cada sección. Al publicar cada página copio su dirección de la barra del navegador.

## Enlace en cada trigger

La guía correcta tiene que llegar en el ticket sin que nadie la elija. Para eso uso el campo **URL** de cada trigger porque Zabbix lo expone con la macro `{TRIGGER.URL}` y ya la puse en la descripción del webhook del PASO 8. En **Data collection > Hosts > Zabbix server > Triggers** abro cada trigger y pego su dirección en **URL**:

| Trigger | Guía en **URL** |
|---|---|
| `CPU alta en {HOST.NAME}` | la página `Guía: CPU alta` |
| `RAM disponible baja en {HOST.NAME}` | la página `Guía: RAM disponible baja` |
| `Disco saturado (iowait) en {HOST.NAME}` | la página `Guía: disco saturado` |

Las direcciones tienen la forma `https://MI-SITIO.atlassian.net/wiki/spaces/OPS/pages/` seguida del número de la página y su título. Pego la que copié de cada una.

## Probar cada guía

Repito las tres cargas y en cada una miro el ticket que se crea:

| Prueba | Comando | El ticket tiene que enlazar a |
|---|---|---|
| CPU | `bash scripts/carga.sh cpu` | `Guía: CPU alta` |
| RAM | `bash scripts/carga.sh ram` | `Guía: RAM disponible baja` |
| Disco | `bash scripts/carga.sh disco` | `Guía: disco saturado` |

En el correo del PASO 6 la línea de la guía también sale ya con su enlace.

Siguiente: [PASO 10: Comprobar el proyecto](10-comprobar-proyecto.md)
