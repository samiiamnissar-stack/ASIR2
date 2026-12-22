# Laboratorio de observabilidad con Prometheus y Grafana

Práctica de 2.º de ASIR. He montado con Docker Compose la infraestructura de una empresa ficticia, CloudServices, y un sistema para vigilarla. Uptime Kuma comprueba si los servicios responden, Prometheus recoge las métricas y Grafana las enseña en paneles.

La hice en Windows con Docker Desktop y PowerShell.

## Qué servicios hay

- NGINX, la web
- Mailpit, correo de pruebas
- RustFS, almacenamiento de objetos
- MongoDB y PostgreSQL, las bases de datos
- Uptime Kuma, mira si cada servicio responde
- Prometheus, guarda las métricas
- Grafana, los paneles y las alertas
- Node Exporter, da los datos de CPU y memoria
- Blackbox Exporter, hace pruebas HTTP y TCP a los servicios

## Qué hay en cada carpeta

- compose.yaml: todos los servicios
- prometheus: la configuración de Prometheus
- grafana: la fuente de datos, que se carga sola al arrancar
- dashboards: los paneles en JSON para importarlos en Grafana
- blackbox: las pruebas HTTP y TCP
- extra3: la tabla de incidencias en SQL
- extra4: la configuración de Prometheus con Blackbox
- capturas: las imágenes de la práctica

## Cómo arrancarlo

Primero se crea el archivo .env a partir del ejemplo y se cambian las contraseñas:

```powershell
Copy-Item .env.example .env
New-Item -ItemType Directory -Force secrets
notepad .env
docker compose up -d nginx mailpit rustfs mongodb postgresql uptime-kuma
```

Después se crean los monitores en Uptime Kuma (http://localhost:3001), se genera una API key y se guarda en secrets/kuma_api_key.txt. Con eso ya se puede arrancar el resto:

```powershell
docker compose up -d
```

Prometheus queda en http://localhost:9090 y Grafana en http://localhost:3000. Los paneles se importan desde la carpeta dashboards.

El .env y la carpeta secrets no están en el repositorio porque tienen contraseñas.

## Los seis servicios de partida

![docker compose ps](capturas/01_docker_compose_ps.png)

En Uptime Kuma puse cinco monitores. NGINX y Mailpit van por HTTP, y RustFS, MongoDB y PostgreSQL por TCP.

![Monitores de Uptime Kuma](capturas/02_monitores_uptime_kuma.png)

## Prometheus

Estas son dos métricas del propio Prometheus, la memoria que usa y las series que guarda:

![Métricas de Prometheus](capturas/03_metricas_prometheus.png)

Uptime Kuma publica sus métricas en /metrics, protegidas con la API key. Sin clave da error 401 y con clave las devuelve:

![Sin clave](capturas/04b_sin_clave_error_401.png)

![Con clave](capturas/04a_metricas_kuma_terminal.png)

Consultas sobre los monitores:

![Consultas de Kuma](capturas/05a_consultas_kuma.png)

![Consultas de Kuma, segunda parte](capturas/05b_consultas_kuma.png)

## Dashboard en Grafana

Servicios disponibles y caídos, targets, historial y tiempo de respuesta:

![Dashboard](capturas/06_dashboard_5_paneles.png)

## CPU y memoria

Con Node Exporter, Prometheus ya tiene tres targets:

![Targets](capturas/07_targets_up.png)

![Consultas de Linux](capturas/08a_consultas_linux.png)

![Consultas de Linux, segunda parte](capturas/08b_consultas_linux.png)

![CPU y memoria en Grafana](capturas/09_cpu_y_memoria.png)

Los datos son del Linux que usa Docker Desktop por debajo, no de mi Windows.

## Experimentos

### 1. Caída de NGINX, de 9:59 a 10:05

Paré NGINX. En monitor_status pasó a 0, pero up siguió en 1, porque Uptime Kuma seguía funcionando y contestando a Prometheus. Lo que había caído era la web.

![Consultas con NGINX parado](capturas/10b_caida_nginx_prometheus.png)

![Historial en Grafana](capturas/10a_caida_nginx_grafana.png)

### 2. Fallo de la monitorización, de 10:06 a 10:09

Paré Node Exporter. Los demás contenedores siguieron bien, pero las gráficas de CPU y memoria se quedaron con un hueco. El sistema no había fallado, solo dejé de verlo.

![up a 0](capturas/11b_node_exporter_up_0.png)

![Los demás siguen en marcha](capturas/11c_resto_contenedores.png)

![Hueco en las gráficas](capturas/11a_hueco_node_exporter.png)

### 3. Pico de RAM y de CPU

Con dos contenedores temporales la memoria subió del 37 % al 63 % y la CPU llegó casi al 100 %. Al terminar, las dos volvieron a lo normal.

![Picos de RAM y CPU](capturas/12_y_13_pico_ram_y_cpu.png)

## Reto: porcentaje de monitores disponibles

```
100 * avg(monitor_status{job="uptime-kuma"} == bool 1)
```

He elegido la opción C porque con un solo número sé si todo va bien o si ha caído algo. Parando NGINX he podido comprobarlo, ya que ha bajado del 100 % al 80 % al fallar un servicio, y el panel ha pasado de verde a amarillo. He usado un Stat en porcentaje porque se lee más fácil, y en el historial se puede ver cuál es el servicio que ha caído.

![Panel y consulta](capturas/14a_fase6_panel_y_consulta.png)

![El 80 % con NGINX parado](capturas/14b_fase6_80_por_ciento.png)

## Extra 1: Node Exporter Full

Importé el dashboard 1860. Necesitaba más recolectores, así que activé netdev para la red, vmstat para los fallos de página y diskstats para el disco. También uname, porque sin él el dashboard no reconoce el equipo.

![Recolectores](capturas/15a_extra1_recolectores.png)

![Vista general y red](capturas/15b_extra1_vista_general_y_red.png)

![Fallos de página](capturas/15c_extra1_fallos_de_pagina.png)

![Operaciones de disco](capturas/15d_extra1_disco.png)

## Extra 2: alerta

La alerta salta si Node Exporter lleva un minuto sin responder. Lo paré, pasó a Firing, y al arrancarlo volvió a Normal.

![Regla](capturas/16a_extra2_regla.png)

![Firing](capturas/16b_extra2_firing.png)

![Normal](capturas/16c_extra2_normal.png)

## Extra 3: incidencias en PostgreSQL

Creé una tabla con las incidencias del enunciado y las de mis experimentos, y la conecté a Grafana. PostgreSQL enseña las horas en UTC, por eso en la terminal sale una hora menos.

![Tabla en PostgreSQL](capturas/17a_extra3_tabla_en_postgresql.png)

![Conexión](capturas/17b_extra3_conexion_ok.png)

![Tabla en Grafana](capturas/17c_extra3_tabla_en_grafana.png)

## Extra 4: Blackbox Exporter

![Targets](capturas/18a_extra4_targets.png)

![Targets, segunda parte](capturas/18b_extra4_targets.png)

![Dashboard](capturas/18c_extra4_dashboard.png)

![Dashboard, segunda parte](capturas/18d_extra4_dashboard.png)

Las fases de una petición: resolve es el tiempo que tarda en traducir el nombre a una IP; connect, lo que tarda en abrir la conexión; tls, en negociar el cifrado, que aquí es 0 porque usamos HTTP; processing, lo que tarda el servidor en empezar a responder, y transfer, en recibir la respuesta.

## Problemas que me encontré

- Windows no me dejaba usar el puerto 9001 de RustFS. En mi .env lo cambié al 19001.
- En Uptime Kuma puse la URL de NGINX con https y daba error de SSL. Era http.
- El comando de RAM del enunciado reserva unos 6 GB y mi Docker tiene 3,7, así que usé uno de 1 GB.
