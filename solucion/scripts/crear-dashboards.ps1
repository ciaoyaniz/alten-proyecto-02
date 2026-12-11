# Crea los dashboards "LAB ..." del laboratorio en Zabbix 7.4 con su API.
# Si un dashboard "LAB ..." ya existe no lo toca, salvo con -Actualizar, que lo vuelve a dejar como aquí.
# Añade a cada host la macro {$LAB.PROYECTO} si no la tiene, para ordenar la tabla del resumen.
# No modifica nada más de los hosts, ni los items, los triggers o los demás dashboards.
param([switch]$Actualizar, [pscredential]$Credencial, [string]$Url = 'http://192.168.60.62:8080/api_jsonrpc.php')

$ErrorActionPreference = 'Stop'
$script:token = $null
$script:ref = 0
$script:avisos = New-Object Collections.Generic.List[string]

function Invoke-Zbx($metodo, $params) {
    $cuerpo = @{ jsonrpc = '2.0'; method = $metodo; params = $params; id = 1 } | ConvertTo-Json -Depth 30 -Compress
    $cab = @{}
    if ($script:token) { $cab['Authorization'] = "Bearer $($script:token)" }
    $r = Invoke-WebRequest -UseBasicParsing -Uri $Url -Method Post -ContentType 'application/json-rpc' -Headers $cab -Body ([Text.Encoding]::UTF8.GetBytes($cuerpo)) -TimeoutSec 60
    $j = [Text.Encoding]::UTF8.GetString($r.RawContentStream.ToArray()) | ConvertFrom-Json
    if ($j.error) { throw "$metodo : $($j.error.message) $($j.error.data)" }
    , $j.result
}

# ---------- Piezas ----------
$verde = '2E7D32'; $rojo = 'C62828'; $ambar = 'B26A00'; $gris = '546E7A'
# Pares valor=color: se aplica el color del mayor valor alcanzado
$bien1 = @(@(0, $rojo), @(1, $verde), @(2, $gris))     # 1 = correcto (agente, puerto, contenedor, quorum)
$bien0 = @(@(0, $verde), @(1, $rojo))                  # 0 = correcto (servicios de Windows, estado de la base)
$bien2 = @(@(0, $rojo), @(1, $ambar), @(2, $verde))    # 2 = correcto (sincronización)
$usoPct = @(@(0, '2E7D32'), @(70, 'F9A825'), @(85, 'C62828'))
$librePct = @(@(0, 'C62828'), @(10, 'F9A825'), @(20, '2E7D32'))

function New-Campo($tipo, $nombre, $valor) { @{ type = $tipo; name = $nombre; value = $valor } }
function New-Ref {
    $n = $script:ref++; $s = ''
    for ($i = 0; $i -lt 5; $i++) { $s = [string][char][int](65 + $n % 26) + $s; $n = [int][math]::Floor($n / 26) }
    $s
}
function New-Widget($tipo, $nombre, $x, $y, $w, $h, $campos) {
    @{ type = $tipo; name = $nombre; x = $x; y = $y; width = $w; height = $h; view_mode = 0; fields = @($campos | ForEach-Object { $_ }) }
}
function Find-Item($nombreHost, $clave) {
    $i = $script:items["$nombreHost|$clave"]
    if (-not $i) { $script:avisos.Add("No existe el item $clave en $nombreHost") }
    $i
}
function Add-Umbral($campos, $umbrales, $prefijo = 'thresholds') {
    $k = 0
    foreach ($u in $umbrales) {
        $campos.Add((New-Campo 1 "$prefijo.$k.color" $u[1]))
        $campos.Add((New-Campo 1 "$prefijo.$k.threshold" "$($u[0])"))
        $k++
    }
}
# Tarjeta con un valor, su hora de lectura y fondo según el umbral
function New-Tarjeta($texto, $nombreHost, $clave, $x, $y, $w, $h, $umbrales, $decimales = 0) {
    $id = Find-Item $nombreHost $clave
    if (-not $id) { return }
    $c = New-Object Collections.Generic.List[object]
    $c.Add((New-Campo 4 'itemid.0' $id))
    $c.Add((New-Campo 0 'show.0' 1)); $c.Add((New-Campo 0 'show.1' 2)); $c.Add((New-Campo 0 'show.2' 3))
    $c.Add((New-Campo 1 'description' $texto))
    $c.Add((New-Campo 0 'desc_size' 14)); $c.Add((New-Campo 0 'desc_v_pos' 0)); $c.Add((New-Campo 0 'desc_bold' 1))
    $c.Add((New-Campo 0 'value_size' 20)); $c.Add((New-Campo 0 'decimal_size' 18)); $c.Add((New-Campo 0 'units_size' 18))
    $c.Add((New-Campo 0 'decimal_places' $decimales))
    $c.Add((New-Campo 0 'time_size' 13)); $c.Add((New-Campo 0 'time_v_pos' 2))
    foreach ($n in 'desc_color', 'value_color', 'units_color', 'time_color') { $c.Add((New-Campo 1 $n 'FFFFFF')) }
    $c.Add((New-Campo 1 'bg_color' $gris))
    if ($umbrales) { Add-Umbral $c $umbrales }
    $r = New-Widget 'item' $texto $x $y $w $h $c
    $r.view_mode = 1   # Sin cabecera: el texto ya va dentro de la tarjeta
    $r
}
function New-Gauge($texto, $nombreHost, $clave, $x, $y, $w, $h, $umbrales) {
    $id = Find-Item $nombreHost $clave
    if (-not $id) { return }
    $c = New-Object Collections.Generic.List[object]
    $c.Add((New-Campo 4 'itemid.0' $id)); $c.Add((New-Campo 1 'min' '0')); $c.Add((New-Campo 1 'max' '100'))
    $c.Add((New-Campo 0 'show.0' 2)); $c.Add((New-Campo 0 'show.1' 5))
    $c.Add((New-Campo 0 'decimal_places' 1)); $c.Add((New-Campo 0 'th_show_arc' 1)); $c.Add((New-Campo 0 'value_size' 22))
    Add-Umbral $c $umbrales
    New-Widget 'gauge' $texto $x $y $w $h $c
}
# Cada serie: @{ h = hosts; i = items; eje = 0|1 }
function New-Grafico($texto, $x, $y, $w, $h, $series, $min, $max) {
    $c = New-Object Collections.Generic.List[object]
    $k = 0
    foreach ($s in $series) {
        $m = 0; foreach ($n in $s.h) { $c.Add((New-Campo 1 "ds.$k.hosts.$m" $n)); $m++ }
        $m = 0; foreach ($n in $s.i) { $c.Add((New-Campo 1 "ds.$k.items.$m" $n)); $m++ }
        if ($s.color) { $c.Add((New-Campo 1 "ds.$k.color" $s.color)) } else { $c.Add((New-Campo 0 "ds.$k.color_palette" $k)) }; $c.Add((New-Campo 0 "ds.$k.width" 2)); $c.Add((New-Campo 0 "ds.$k.fill" 1))
        if ($s.eje) { $c.Add((New-Campo 0 "ds.$k.axisy" 1)) }
        $k++
    }
    if ($null -ne $min) { $c.Add((New-Campo 1 'lefty_min' "$min")) }
    if ($null -ne $max) { $c.Add((New-Campo 1 'lefty_max' "$max")) }
    $total = ($series | ForEach-Object { $_.h.Count * $_.i.Count } | Measure-Object -Sum).Sum
    $c.Add((New-Campo 0 'legend_lines' ([math]::Max(3, [int][math]::Ceiling($total / 3))))); $c.Add((New-Campo 0 'legend_columns' $(if ($total -gt 4) { 3 } else { 1 })))
    $c.Add((New-Campo 0 'simple_triggers' 1)); $c.Add((New-Campo 0 'show_problems' 1))
    $c.Add((New-Campo 1 'reference' (New-Ref)))
    New-Widget 'svggraph' $texto $x $y $w $h $c
}
function New-Problemas($hosts, $x, $y, $w, $h) {
    $c = New-Object Collections.Generic.List[object]
    $c.Add((New-Campo 0 'show' 3)); $c.Add((New-Campo 0 'show_lines' 25))
    $k = 0; foreach ($n in $hosts) { $c.Add((New-Campo 3 "hostids.$k" $script:hosts[$n])); $k++ }
    $c.Add((New-Campo 1 'reference' (New-Ref)))
    New-Widget 'problems' 'Problemas activos' $x $y $w $h $c
}
# Las filas van por nombre, o con -PorProyecto por la macro {$LAB.PROYECTO} en una primera columna
# Cada columna: @{ t = título; i = item; texto = $true | barra = $true; u = umbrales; d = decimales }
function New-Tabla($texto, $hosts, $x, $y, $w, $h, $columnas, [switch]$PorProyecto) {
    $c = New-Object Collections.Generic.List[object]
    $k = 0; foreach ($n in $hosts) { $c.Add((New-Campo 3 "hostids.$k" $script:hosts[$n])); $k++ }
    $k = 0
    if ($PorProyecto) {
        $c.Add((New-Campo 1 'columns.0.name' 'Proyecto')); $c.Add((New-Campo 0 'columns.0.data' 3)); $c.Add((New-Campo 1 'columns.0.text' '{$LAB.PROYECTO}'))
        $k = 1
    }
    $c.Add((New-Campo 1 "columns.$k.name" 'Máquina')); $c.Add((New-Campo 0 "columns.$k.data" 2))
    $k++
    foreach ($col in $columnas) {
        $c.Add((New-Campo 1 "columns.$k.name" $col.t)); $c.Add((New-Campo 0 "columns.$k.data" 1)); $c.Add((New-Campo 1 "columns.$k.item" $col.i))
        if ($col.texto) { $c.Add((New-Campo 0 "columns.$k.display_value_as" 1)) }
        elseif ($col.barra) {
            $c.Add((New-Campo 0 "columns.$k.display" 2)); $c.Add((New-Campo 1 "columns.$k.min" '0')); $c.Add((New-Campo 1 "columns.$k.max" '100'))
            Add-Umbral $c $usoPct "columns.$k.thresholds"
        }
        $c.Add((New-Campo 0 "columns.$k.decimal_places" ([int]$col.d)))
        $k++
    }
    $c.Add((New-Campo 0 'column' 0)); $c.Add((New-Campo 0 'show_lines' 25)); $c.Add((New-Campo 1 'reference' (New-Ref)))
    New-Widget 'tophosts' $texto $x $y $w $h $c
}

function New-Panal($hosts, $x, $y, $w, $h) {
    $c = New-Object Collections.Generic.List[object]
    $k = 0; foreach ($n in $hosts) { $c.Add((New-Campo 3 "hostids.$k" $script:hosts[$n])); $k++ }
    $c.Add((New-Campo 1 'items.0' 'Zabbix agent availability'))
    $c.Add((New-Campo 1 'primary_label' '{HOST.NAME}')); $c.Add((New-Campo 1 'primary_label_color' 'FFFFFF'))
    foreach ($n in 'primary', 'secondary') { $c.Add((New-Campo 0 "${n}_label_size_type" 1)); $c.Add((New-Campo 0 "${n}_label_size" 20)) }
    $c.Add((New-Campo 1 'secondary_label' '{ITEM.LASTVALUE}')); $c.Add((New-Campo 1 'secondary_label_color' 'FFFFFF'))
    $c.Add((New-Campo 1 'bg_color' $gris))
    Add-Umbral $c $bien1
    $c.Add((New-Campo 1 'reference' (New-Ref)))
    New-Widget 'honeycomb' 'Disponibilidad de las máquinas' $x $y $w $h $c
}

# ---------- Sesión ----------
if (-not $Credencial) {
    $u = Read-Host 'Usuario de Zabbix (Intro = Admin)'
    if (-not $u) { $u = 'Admin' }
    $Credencial = New-Object pscredential($u, (Read-Host 'Clave de Zabbix (no se ve al escribir)' -AsSecureString))
}
$script:token = Invoke-Zbx 'user.login' @{ username = $Credencial.UserName; password = $Credencial.GetNetworkCredential().Password }

try {
    $script:hosts = @{}; $porId = @{}; $script:items = @{}
    foreach ($x in (Invoke-Zbx 'host.get' @{ output = @('hostid', 'host') })) { $script:hosts[$x.host] = $x.hostid; $porId[$x.hostid] = $x.host }
    foreach ($x in (Invoke-Zbx 'item.get' @{ output = @('itemid', 'hostid', 'key_'); monitored = $true })) { $script:items["$($porId[$x.hostid])|$($x.key_)"] = $x.itemid }

    $todos = 'Zabbix server', 'vm-ubu-app', 'vm-ubu-pgsql', 'vm-win-dc01', 'vm-win-sql01', 'vm-win-sql02', 'vm-ubu-pgsql01', 'vm-ubu-pgsql02', 'vm-ubu-pgsql03'
    foreach ($n in $todos) { if (-not $script:hosts[$n]) { throw "Falta el host $n en Zabbix" } }
    foreach ($n in 'vm-ubu-k8s', 'vm-w11-cli01', 'vm-ubu-web') { if ($script:hosts[$n]) { $todos += $n } }   # Solo si ya están dadas de alta
    $agente = 'zabbix[host,agent,available]'
    $dash = [ordered]@{}

    # Orden en que se crearon las máquinas con los proyectos
    $proyecto = [ordered]@{
        'vm-ubu-app' = 'P1-1'; 'vm-ubu-pgsql' = 'P1-2'; 'Zabbix server' = 'P2-1'; 'vm-win-dc01' = 'P3-1'; 'vm-w11-cli01' = 'P3-2'
        'vm-win-sql01' = 'P4-1'; 'vm-win-sql02' = 'P4-2'; 'vm-ubu-pgsql01' = 'P5-1'; 'vm-ubu-pgsql02' = 'P5-2'; 'vm-ubu-pgsql03' = 'P5-3'; 'vm-ubu-k8s' = 'P6-1'; 'vm-ubu-web' = 'P7-1'
    }
    $ya = @{}
    foreach ($m in (Invoke-Zbx 'usermacro.get' @{ output = @('hostid', 'macro'); filter = @{ macro = @('{$LAB.PROYECTO}') } })) { $ya[$m.hostid] = 1 }
    foreach ($n in $proyecto.Keys) {
        $id = $script:hosts[$n]
        if ($id -and -not $ya[$id]) {
            [void](Invoke-Zbx 'usermacro.create' @{ hostid = $id; macro = '{$LAB.PROYECTO}'; value = $proyecto[$n]; description = 'Orden en la tabla de LAB Resumen' })
            Write-Output "MACRO  $n $($proyecto[$n])"
        }
    }

    # ---------- Resumen ----------
    $dash['LAB Resumen'] = @(
        New-Panal $todos 0 0 44 5
        New-Widget 'problemsbysv' 'Problemas por gravedad' 44 0 28 2 @((New-Campo 0 'show_type' 1), (New-Campo 1 'reference' (New-Ref)))
        New-Widget 'hostavail' 'Agentes' 44 2 28 3 @((New-Campo 0 'interface_type.0' 1))
        New-Tabla 'Carga de las máquinas' $todos 0 5 36 6 @(
            @{ t = 'CPU'; i = 'CPU utilization'; barra = $true; d = 1 }
            @{ t = 'Memoria usada'; i = 'Memory utilization'; barra = $true; d = 1 }) -PorProyecto
        New-Problemas $todos 36 5 36 6
        New-Grafico 'CPU (%)' 0 11 36 5 @(, @{ h = $todos; i = @('CPU utilization') }) 0 100
        New-Grafico 'Memoria usada (%)' 36 11 36 5 @(, @{ h = $todos; i = @('Memory utilization') }) 0 100
    )

    # ---------- P1 ----------
    $p1 = 'vm-ubu-app', 'vm-ubu-pgsql'
    $pgArg = '"{$PG.CONNSTRING.AGENT2}","{$PG.USER}","{$PG.PASSWORD}","{$PG.DATABASE}"'
    $dash['LAB P1 · Aplicación y PostgreSQL'] = @(
        New-Tarjeta 'Agente vm-ubu-app' 'vm-ubu-app' $agente 0 0 12 2 $bien1
        New-Tarjeta 'Contenedor alten-app' 'vm-ubu-app' 'docker.container_info.state.running["/alten-app"]' 12 0 12 2 $bien1
        New-Tarjeta 'App encendida desde hace' 'vm-ubu-app' 'system.uptime' 24 0 12 2 $null
        New-Tarjeta 'Agente vm-ubu-pgsql' 'vm-ubu-pgsql' $agente 36 0 12 2 $bien1
        New-Tarjeta 'PostgreSQL' 'vm-ubu-pgsql' "pgsql.ping[$pgArg]" 48 0 12 2 $bien1
        New-Tarjeta 'Conexiones usadas' 'vm-ubu-pgsql' 'pgsql.connections.sum.total_pct' 60 0 12 2 @(@(0, $verde), @(70, $ambar), @(90, $rojo))
        New-Grafico 'Contenedor alten-app: CPU y memoria' 0 2 36 5 @(@{ h = @('vm-ubu-app'); i = @('Container /alten-app: CPU percent usage'); color = '1E88E5' }, @{ h = @('vm-ubu-app'); i = @('Container /alten-app: Memory usage total'); eje = 1; color = 'F4511E' }) 0
        New-Grafico 'PostgreSQL: transacciones por segundo' 36 2 36 5 @(, @{ h = @('vm-ubu-pgsql'); i = @('Dbstat: Committed transactions per second', 'Dbstat: Roll backed transactions per second') }) 0
        New-Grafico 'CPU (%)' 0 7 24 5 @(, @{ h = $p1; i = @('CPU utilization') }) 0 100
        New-Grafico 'Memoria usada (%)' 24 7 24 5 @(, @{ h = $p1; i = @('Memory utilization') }) 0 100
        New-Grafico 'Espacio usado en / (%)' 48 7 24 5 @(, @{ h = $p1; i = @('FS [/]: Space: Used, in %') }) 0 100
        New-Problemas $p1 0 12 72 5
    )

    # ---------- P2 ----------
    $p2 = 'Zabbix server', 'vm-ubu-app', 'vm-ubu-pgsql'
    $dash['LAB P2 · Zabbix, Docker y PostgreSQL'] = @(
        New-Tarjeta 'Agente vm-ubu-zbx' 'Zabbix server' $agente 0 0 12 2 $bien1
        New-Tarjeta 'Agente vm-ubu-app' 'vm-ubu-app' $agente 12 0 12 2 $bien1
        New-Tarjeta 'Agente vm-ubu-pgsql' 'vm-ubu-pgsql' $agente 24 0 12 2 $bien1
        New-Tarjeta 'Contenedor alten-app' 'vm-ubu-app' 'docker.container_info.state.running["/alten-app"]' 36 0 12 2 $bien1
        New-Tarjeta 'PostgreSQL' 'vm-ubu-pgsql' "pgsql.ping[$pgArg]" 48 0 12 2 $bien1
        New-Tarjeta 'Conexiones usadas' 'vm-ubu-pgsql' 'pgsql.connections.sum.total_pct' 60 0 12 2 @(@(0, $verde), @(70, $ambar), @(90, $rojo))
        New-Grafico 'CPU (%)' 0 2 24 5 @(, @{ h = $p2; i = @('CPU utilization') }) 0 100
        New-Grafico 'RAM disponible (%)' 24 2 24 5 @(, @{ h = $p2; i = @('Available memory in %') }) 0 100
        New-Grafico 'CPU esperando al disco (%)' 48 2 24 5 @(, @{ h = $p2; i = @('CPU iowait time') }) 0
        New-Grafico 'Contenedor alten-app: CPU y memoria' 0 7 24 5 @(@{ h = @('vm-ubu-app'); i = @('Container /alten-app: CPU percent usage'); color = '1E88E5' }, @{ h = @('vm-ubu-app'); i = @('Container /alten-app: Memory usage total'); eje = 1; color = 'F4511E' }) 0
        New-Grafico 'PostgreSQL: transacciones por segundo' 24 7 24 5 @(, @{ h = @('vm-ubu-pgsql'); i = @('Dbstat: Committed transactions per second', 'Dbstat: Roll backed transactions per second') }) 0
        New-Grafico 'PostgreSQL: conexiones' 48 7 24 5 @(, @{ h = @('vm-ubu-pgsql'); i = @('Connections sum: Active', 'Connections sum: Idle', 'Connections sum: Total') }) 0
        New-Grafico 'Espacio usado en / (%)' 0 12 24 5 @(, @{ h = $p2; i = @('FS [/]: Space: Used, in %') }) 0 100
        New-Problemas $p2 24 12 48 5
    )

    # ---------- P3 ----------
    $dc = 'vm-win-dc01'
    $dash['LAB P3 · Dominio Windows'] = @(
        New-Tarjeta 'Agente vm-win-dc01' $dc $agente 0 0 12 2 $bien1
        New-Tarjeta 'AD DS (0 = en marcha)' $dc 'service.info[NTDS,state]' 12 0 12 2 $bien0
        New-Tarjeta 'DNS (0 = en marcha)' $dc 'service.info[DNS,state]' 24 0 12 2 $bien0
        New-Tarjeta 'DHCP (0 = en marcha)' $dc 'service.info[DHCPServer,state]' 36 0 12 2 $bien0
        New-Tarjeta 'Ping al cliente (0 = no)' $dc 'icmppingsec[192.168.60.220]' 48 0 12 2 @(@(0, $rojo), @('0.000001', $verde), @(0.1, $ambar)) 2
        New-Tarjeta 'Encendido desde hace' $dc 'system.uptime' 60 0 12 2 $null
        New-Gauge 'CPU' $dc 'perf_counter_en["\Processor(_Total)\% Processor Time"]' 0 2 12 4 $usoPct
        New-Gauge 'Memoria usada' $dc 'vm.memory.util' 12 2 12 4 $usoPct
        New-Gauge 'Disco C: libre' $dc 'vfs.fs.size[C:,pfree]' 24 2 12 4 $librePct
        New-Problemas @($dc) 36 2 36 4
        New-Grafico 'CPU y RAM disponible (%)' 0 6 36 5 @(@{ h = @($dc); i = @('CPU: uso total'); color = '1E88E5' }, @{ h = @($dc); i = @('RAM: disponible'); color = 'F4511E' }) 0 100
        New-Grafico 'Latencia' 36 6 36 5 @(@{ h = @($dc); i = @('Latencia hacia vm-win-dc01'); color = '1E88E5' }, @{ h = @($dc); i = @('Latencia hacia vm-w11-cli01'); color = 'F4511E' }) 0
        New-Grafico 'Servicios (0 = en marcha)' 0 11 36 4 @(, @{ h = @($dc); i = @('Servicio AD DS', 'Servicio DNS', 'Servicio DHCP') }) 0
        New-Grafico 'Espacio libre en C: (%)' 36 11 36 4 @(, @{ h = @($dc); i = @('Disco C: libre') }) 0 100
    )

    # Cliente Windows 11, si ya está dado de alta
    $cl = 'vm-w11-cli01'
    if ($script:hosts[$cl]) {
        $dash['LAB P3 · Dominio Windows'] += @(
            New-Tarjeta 'Agente vm-w11-cli01' $cl $agente 0 15 12 2 $bien1
            New-Tarjeta 'Cliente encendido desde hace' $cl 'system.uptime' 12 15 12 2 $null
            New-Problemas @($cl) 0 17 24 3
            New-Grafico 'Cliente: CPU y memoria usada (%)' 24 15 24 5 @(@{ h = @($cl); i = @('CPU utilization'); color = '1E88E5' }, @{ h = @($cl); i = @('Memory utilization'); color = 'F4511E' }) 0 100
            New-Grafico 'Cliente: espacio usado (%)' 48 15 24 5 @(, @{ h = @($cl); i = @('FS [(C:)]: Space: Used, in %') }) 0 100
        )
    }

    # ---------- P4 ----------
    $sql = 'vm-win-sql01', 'vm-win-sql02'
    $puerto = 'net.tcp.service[tcp,{$MSSQL.HOST},{$MSSQL.PORT}]'
    $w = New-Object Collections.Generic.List[object]
    $fila = 0
    foreach ($n in $sql) {
        $w.Add((New-Tarjeta "Agente $n" $n $agente 0 $fila 12 2 $bien1))
        $w.Add((New-Tarjeta "SQL Server en $n" $n $puerto 12 $fila 12 2 $bien1))
        $w.Add((New-Tarjeta "Clúster en $n" $n 'service.info["ClusSvc",state]' 24 $fila 12 2 $bien0))
        $w.Add((New-Tarjeta "Principal según $n" $n 'mssql.primary_replica["ag-ventas"]' 36 $fila 12 2 $null))
        $w.Add((New-Tarjeta "ag-ventas en $n" $n 'mssql.synchronization_health["ag-ventas"]' 48 $fila 12 2 $bien2))
        $w.Add((New-Tarjeta "Quorum en $n" $n 'mssql.quorum.state.[pro04-clu]' 60 $fila 12 2 $bien1))
        $fila += 2
    }
    $x = 0
    foreach ($m in @(@('Nodo vm-win-sql01', 'vm-win-sql01'), @('Nodo vm-win-sql02', 'vm-win-sql02'), @('Testigo del clúster', 'Testigo del recurso compartido de archivos'))) {
        $w.Add((New-Tarjeta $m[0] 'vm-win-sql01' "mssql.quorum_members.member_state.[$($m[1])]" $x 4 12 2 $bien1)); $x += 12
    }
    foreach ($n in $sql) { $w.Add((New-Tarjeta "TiendaVentas en $n" $n 'mssql.db.state["TiendaVentas"]' $x 4 18 2 $bien0)); $x += 18 }
    $w.Add((New-Grafico 'CPU (%)' 0 6 24 5 @(, @{ h = $sql; i = @('CPU utilization') }) 0 100))
    $w.Add((New-Grafico 'Memoria usada (%)' 24 6 24 5 @(, @{ h = $sql; i = @('Memory utilization') }) 0 100))
    $w.Add((New-Grafico 'Colas hacia la réplica (log y redo)' 48 6 24 5 @(, @{ h = $sql; i = @("*Non-Local DB*Log queue size", "*Non-Local DB*Redo log queue size") }) 0))
    $w.Add((New-Grafico 'Peticiones por segundo' 0 11 24 5 @(, @{ h = $sql; i = @('Batch requests per second') }) 0))
    $w.Add((New-Grafico 'Usuarios conectados' 24 11 24 5 @(, @{ h = $sql; i = @('Number of users connected') }) 0))
    $w.Add((New-Grafico 'Permanencia de páginas en memoria' 48 11 24 5 @(, @{ h = $sql; i = @('Page life expectancy') }) 0))
    $w.Add((New-Problemas $sql 0 16 72 5))
    $dash['LAB P4 · SQL Server Always On'] = $w.ToArray()

    # ---------- P5 ----------
    $pg = 'vm-ubu-pgsql01', 'vm-ubu-pgsql02', 'vm-ubu-pgsql03'
    $w = New-Object Collections.Generic.List[object]
    $x = 0
    foreach ($n in $pg) {
        $w.Add((New-Tarjeta "Agente $n" $n $agente $x 0 12 2 $bien1))
        $w.Add((New-Tarjeta 'API REST (1 = responde)' $n 'net.tcp.service[http,{HOST.CONN},{$PATRONI.PORT}]' ($x + 12) 0 12 2 $bien1))
        $w.Add((New-Tarjeta "Rol de $n" $n 'patroni.role' $x 2 12 2 $null))
        $w.Add((New-Tarjeta 'Miembros que ve este nodo' $n 'patroni.cluster.members' ($x + 12) 2 12 2 @(@(0, $rojo), @(2, $ambar), @(3, $verde))))
        $x += 24
    }
    $w.Add((New-Tabla 'Clúster postgres-ha' $pg 0 4 72 4 @(
                @{ t = 'Rol'; i = 'Patroni: rol'; texto = $true }
                @{ t = 'PostgreSQL'; i = 'Patroni: estado de PostgreSQL'; texto = $true }
                @{ t = 'Replicación'; i = 'Patroni: estado de la replicación'; texto = $true }
                @{ t = 'Retraso'; i = 'Patroni: retraso de replicación' }
                @{ t = 'PRIMARY'; i = 'Patroni: PRIMARY del clúster'; texto = $true }
                @{ t = 'Timeline'; i = 'Patroni: timeline' }
                @{ t = 'patroni'; i = 'Servicio patroni'; texto = $true }
                @{ t = 'etcd'; i = 'Servicio etcd'; texto = $true })))
    $w.Add((New-Grafico 'Retraso de replicación' 0 8 24 5 @(, @{ h = $pg; i = @('Patroni: retraso de replicación') }) 0))
    $w.Add((New-Grafico 'Timeline (sube con cada cambio de PRIMARY)' 24 8 24 5 @(, @{ h = $pg; i = @('Patroni: timeline') })))
    $w.Add((New-Grafico 'Número de PRIMARY (tiene que ser 1)' 48 8 24 5 @(, @{ h = $pg; i = @('Patroni: número de PRIMARY') }) 0))
    $w.Add((New-Grafico 'CPU (%)' 0 13 36 5 @(, @{ h = $pg; i = @('CPU utilization') }) 0 100))
    $w.Add((New-Grafico 'Memoria usada (%)' 36 13 36 5 @(, @{ h = $pg; i = @('Memory utilization') }) 0 100))
    $w.Add((New-Problemas $pg 0 18 72 5))
    $dash['LAB P5 · PostgreSQL Patroni'] = $w.ToArray()

    # ---------- P6 ----------
    $k8 = 'vm-ubu-k8s'
    if ($script:hosts[$k8]) {
        $nginx = 'net.tcp.service[http,{HOST.CONN},30080]'
        $dash['LAB P6 · Kubernetes'] = @(
            New-Tarjeta 'Agente vm-ubu-k8s' $k8 $agente 0 0 12 2 $bien1
            New-Tarjeta 'API de Kubernetes' $k8 'k8s.api' 12 0 12 2 $bien1
            New-Tarjeta 'Nodos Ready (de 3)' $k8 'k8s.nodos.ready' 24 0 12 2 @(@(0, $rojo), @(2, $ambar), @(3, $verde))
            New-Tarjeta 'Réplicas de Nginx (de 2)' $k8 'k8s.nginx.disponibles' 36 0 12 2 @(@(0, $rojo), @(1, $ambar), @(2, $verde))
            New-Tarjeta 'Nginx en el 30080' $k8 $nginx 48 0 12 2 $bien1
            New-Tarjeta 'Reinicios de los Pods' $k8 'k8s.nginx.reinicios' 60 0 12 2 $null
            New-Tarjeta 'Nodos del clúster k8s' $k8 'k8s.nodos.texto' 0 2 48 2 $null
            New-Tarjeta 'Imagen de Nginx' $k8 'k8s.nginx.imagen' 48 2 24 2 $null
            New-Grafico 'Réplicas de Nginx' 0 4 24 5 @(@{ h = @($k8); i = @('Nginx: réplicas deseadas'); color = 'F4511E' }, @{ h = @($k8); i = @('Nginx: réplicas disponibles'); color = '1E88E5' }) 0
            New-Grafico 'Nodos' 24 4 24 5 @(@{ h = @($k8); i = @('K8s: nodos'); color = 'F4511E' }, @{ h = @($k8); i = @('K8s: nodos Ready'); color = '1E88E5' }) 0
            New-Grafico 'Tiempo de respuesta de Nginx' 48 4 24 5 @(, @{ h = @($k8); i = @('Nginx: tiempo de respuesta'); color = '1E88E5' }) 0
            New-Grafico 'CPU y memoria usada (%)' 0 9 36 5 @(@{ h = @($k8); i = @('CPU utilization'); color = '1E88E5' }, @{ h = @($k8); i = @('Memory utilization'); color = 'F4511E' }) 0 100
            New-Problemas @($k8) 36 9 36 5
        )
    }

    # ---------- P7 ----------
    $wb = 'vm-ubu-web'
    if ($script:hosts[$wb]) {
        $dash['LAB P7 · Despliegue continuo'] = @(
            New-Tarjeta 'Agente vm-ubu-web' $wb $agente 0 0 12 2 $bien1
            New-Tarjeta 'HTTPS en el 443' $wb 'net.tcp.service[https,{HOST.CONN},443]' 12 0 12 2 $bien1
            New-Tarjeta 'Contenedor proxy' $wb 'web.proxy.ok' 24 0 12 2 $bien1
            New-Tarjeta 'Contenedor app' $wb 'web.app.ok' 36 0 12 2 $bien1
            New-Tarjeta 'Contenedor db' $wb 'web.db.ok' 48 0 12 2 $bien1
            New-Tarjeta 'Estado de /salud' $wb 'web.salud' 60 0 12 2 $null
            New-Tarjeta 'Versión desplegada' $wb 'web.version' 0 2 24 2 $null
            New-Tarjeta 'Última ejecución del actualizador' $wb 'web.actualizador' 24 2 24 2 $null
            New-Tarjeta 'Encendido desde hace' $wb 'system.uptime' 48 2 24 2 $null
            New-Grafico 'Tiempo de respuesta de HTTPS' 0 4 24 5 @(, @{ h = @($wb); i = @('HTTPS: tiempo de respuesta'); color = '1E88E5' }) 0
            New-Grafico 'CPU y memoria usada (%)' 24 4 24 5 @(@{ h = @($wb); i = @('CPU utilization'); color = '1E88E5' }, @{ h = @($wb); i = @('Memory utilization'); color = 'F4511E' }) 0 100
            New-Grafico 'Espacio usado en / (%)' 48 4 24 5 @(, @{ h = @($wb); i = @('FS [/]: Space: Used, in %') }) 0 100
            New-Problemas @($wb) 0 9 72 5
        )
    }

    # ---------- Guardar ----------
    $actuales = @{}
    foreach ($d in (Invoke-Zbx 'dashboard.get' @{ output = @('dashboardid', 'name') })) { $actuales[$d.name] = $d.dashboardid }
    foreach ($nombre in $dash.Keys) {
        $widgets = @($dash[$nombre] | Where-Object { $_ })
        $paginas = @(@{ name = ''; display_period = 0; widgets = $widgets })
        try {
            if (-not $actuales[$nombre]) {
                $r = Invoke-Zbx 'dashboard.create' @{ name = $nombre; display_period = 30; auto_start = 0; private = 1; pages = $paginas }
                $que = 'CREADO'; $id = $r.dashboardids[0]
            }
            elseif ($Actualizar) {
                $r = Invoke-Zbx 'dashboard.update' @{ dashboardid = $actuales[$nombre]; pages = $paginas }
                $que = 'ACTUALIZADO'; $id = $actuales[$nombre]
            }
            else { Write-Output "YA EXISTE  $nombre (sin cambios)"; continue }
            $v = Invoke-Zbx 'dashboard.get' @{ output = @('name'); dashboardids = @($id); selectPages = 'extend' }
            Write-Output "$que  $id  $nombre  widgets enviados $($widgets.Count), guardados $(@($v[0].pages[0].widgets).Count)"
        }
        catch { Write-Output "FALLO  $nombre  $($_.Exception.Message)" }
    }
    foreach ($a in $script:avisos) { Write-Output "AVISO  $a" }
    Write-Output 'TERMINADO'
}
finally { try { [void](Invoke-Zbx 'user.logout' @()) } catch {} }

# Opciones configuradas:
# ----------------------
# -Actualizar -> vuelve a dejar los dashboards LAB como están aquí
# private = 1 -> solo los ve mi usuario y los administradores
# Read-Host -AsSecureString -> la contraseña no se ve ni se guarda
# user.logout en finally -> cierra la sesión de la API aunque algo falle
