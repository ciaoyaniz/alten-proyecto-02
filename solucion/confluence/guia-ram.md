# Guía de resolución: RAM disponible baja

## Síntoma

Zabbix abre el problema "RAM disponible baja" cuando la memoria disponible baja del 15 % durante un minuto.

## Comprobar

1. Entrar por SSH a la VM que aparece en el ticket.
2. Ver la memoria disponible de verdad: `free -h` (columna `available`).
3. Ver los procesos que más memoria usan: `ps aux --sort=-%mem | head -n 10`.
4. Mirar si el núcleo ha matado algún proceso: `sudo dmesg | grep -i "out of memory"`.

## Resolver

1. Parar o reiniciar el proceso que acapara la memoria.
2. Si es un contenedor, limitarlo con `mem_limit` en su Compose.
3. Si la necesidad es permanente, ampliar la RAM de la VM.

## Escalar

Si el núcleo ya ha matado procesos o la memoria no se libera al parar el servicio, abrir una incidencia de nivel 2 con la salida de `free -h` y de `dmesg`.
