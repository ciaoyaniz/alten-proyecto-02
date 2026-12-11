# Guía de resolución: CPU alta

## Síntoma

Zabbix abre el problema "CPU alta" cuando la CPU ocupada (sin contar la espera de disco) supera el 80 % durante un minuto.

## Comprobar

1. Entrar por SSH a la VM que aparece en el ticket.
2. Ver qué proceso consume: `top -b -n 1 | head -n 15`.
3. Mirar si es un contenedor: `docker stats --no-stream`.
4. Revisar si coincide con una carga programada (copias, actualizaciones).

## Resolver

1. Si es un proceso que no debería estar, pararlo con `systemctl stop <servicio>` o `docker stop <contenedor>`.
2. Si es una carga legítima, valorar más vCPU para la VM.
3. Esperar un minuto: el problema pasa a RESOLVED cuando la CPU baja del 80 %.

## Escalar

Si la CPU sigue alta sin un proceso que lo explique, abrir una incidencia de nivel 2 con la salida de `top` adjunta.
