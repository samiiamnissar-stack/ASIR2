# Centro de monitorización de servicios con Uptime Kuma

Práctica de 2.º ASIR. Montaje de un pequeño centro de monitorización para la empresa ficticia **CloudServices S.L.** con Uptime Kuma, supervisando servicios internos (NGINX y Mailpit en Docker) y servicios externos (DNS, example.com y Wikipedia).

En la segunda parte (apartado 8) se amplía con tres servicios de datos: MinIO, MongoDB y PostgreSQL.

Entorno: WSL (Ubuntu) con Docker 29.9.2 y Docker Compose v5.6.1.

## Estructura

```
uptime-kuma-monitorizacion/
├── compose.yml
├── .env.example     # plantilla de credenciales (el .env real no se sube)
├── web/
│   ├── index.html   # portal corporativo
│   └── salud.html   # página con la palabra clave SERVICIO_OK
└── capturas/
```

## 1. Infraestructura

El `compose.yml` levanta tres servicios en la red `monitorizacion` (tipo bridge):

| Servicio | Imagen | Puerto (solo 127.0.0.1) | Notas |
|---|---|---|---|
| uptime-kuma | louislam/uptime-kuma:2.5.11 | 3001 | Volumen `kuma-data` en `/app/data`, `restart: unless-stopped` |
| web | nginx:stable-alpine | 8080 → 80 | `./web` montado en solo lectura (`:ro`), `restart: "no"` |
| mailpit | ghcr.io/axllent/mailpit:v1.33.1 | 8025 | El SMTP (1025) solo es accesible desde la red interna |

```bash
docker compose up -d
docker compose ps
```

![compose.yml](capturas/01-compose-yml.png)
![docker compose ps](capturas/02-docker-compose-ps.png)

Las tres aplicaciones abiertas en el navegador: portal en `localhost:8080`, Mailpit en `localhost:8025` y el asistente inicial de Kuma (base de datos SQLite).

![Portal](capturas/02c-portal-web-8080.png)
![Mailpit](capturas/02d-mailpit-8025.png)
![Asistente Kuma](capturas/02b-kuma-asistente-sqlite.png)

## 2. Monitores

| Monitor | Tipo | Destino | Intervalo |
|---|---|---|---|
| Portal corporativo | HTTP(s) | `http://web:80/` | 30 s |
| Servidor web-TCP | TCP Port | `web:80` | 30 s |
| Portal - Comprobación funcional | HTTP(s) - Palabra clave | `http://web/salud.html` → `SERVICIO_OK` | 30 s |
| Correo interno - SMTP | TCP Port | `mailpit:1025` | 60 s |
| example.com (DNS) | DNS, registro A | `example.com` vía 1.1.1.1 | 60 s |
| Web externa - Example | HTTP(s) | `https://example.com/` | 120 s |
| wikipedia (opcional) | HTTP(s) | `https://www.wikipedia.org/` | — |

Los monitores internos usan el nombre del servicio (`web`, `mailpit`) y no `localhost`, porque Kuma se ejecuta dentro de su contenedor y resuelve a los demás por el DNS interno de Docker.

![Panel de monitores](capturas/03-panel-monitores.png)

### Prueba de la palabra clave

Se cambió `SERVICIO_OK` por `SERVICIO_ERROR` en `salud.html`. El monitor de palabra clave pasó a **Caído** («200 - OK, but keyword is not in…»), mientras que el HTTP básico siguió en verde: el servidor respondía, pero el contenido no era el esperado. Al restaurar el texto volvió a **Funcional**.

![SERVICIO_ERROR](capturas/03d-salud-servicio-error.png)
![Monitor caído](capturas/03e-palabra-clave-caido.png)
![Recuperado](capturas/03g-palabra-clave-recuperado.png)

### Certificado TLS

En el monitor HTTPS de example.com se ve la caducidad del certificado (2027-02-23, 87 días) y la del dominio.

![Certificado](capturas/03j-monitor-https-example-certificado.png)

### Etiquetas

Etiquetas `Servicios internos` y `Servicios externos`.

![Etiquetas](capturas/04-etiquetas.png)

## 3. Alertas con Mailpit

Notificación SMTP «Avisos del equipo de sistemas»: servidor `mailpit`, puerto 1025, sin TLS ni autenticación, de `monitor@laboratorio.test` a `tecnico@laboratorio.test`, asociada al monitor *Portal corporativo*.

Primero el correo de prueba y después, con `docker compose stop web`, el aviso de caída (`connect EHOSTUNREACH 172.19.0.3:80`).

![Correo de prueba](capturas/05a-mailpit-correo-prueba.png)
![Aviso de caída](capturas/05-mailpit-aviso-caida.png)

## 4. Página de estado

Slug `cloudservices` (`http://localhost:3001/status/cloudservices`), con un grupo de servicios internos y otro de servicios externos de referencia.

![Página de estado](capturas/06-pagina-estado.png)

## 5. Incidencia

Con el servidor web parado se publicó la incidencia «Incidencia en el portal corporativo» (estilo advertencia). Al recuperar NGINX se resolvió.

![Crear incidencia](capturas/07b-crear-incidencia.png)
![Incidencia publicada](capturas/07-incidencia-publicada.png)

## 6. Mantenimiento

Ventana única «Actualización del portal corporativo» sobre el monitor *Portal corporativo*, zona horaria Europe/Madrid.

![Mantenimiento programado](capturas/08a-mantenimiento-programado.png)
![Página de estado en mantenimiento](capturas/08-pagina-estado-mantenimiento.png)
![Monitor en azul](capturas/09-dashboard-mantenimiento-azul.png)

Al parar `web` durante la ventana, *Portal corporativo* quedó en mantenimiento (azul), pero *Servidor web-TCP* y *Portal - Comprobación funcional* sí se marcaron como caídos porque no estaban incluidos en el mantenimiento.

![Web parado durante el mantenimiento](capturas/09b-web-parado-durante-mantenimiento.png)

## 7. Finalización

Todos los monitores de nuevo operativos y sin mantenimientos activos.

![Servicios restaurados](capturas/10-servicios-restaurados.png)

Para parar sin perder la configuración: `docker compose down` (el volumen `kuma-data` se conserva). Para volver a arrancar: `docker compose up -d`.

## 8. Ampliación: Data Services

Con el centro de monitorización ya montado, CloudServices necesita tres servicios de datos más:

- **MinIO**: almacenamiento de objetos (compatible con S3).
- **MongoDB**: base de datos documental (NoSQL).
- **PostgreSQL**: base de datos relacional.

Los tres van en la misma red `monitorizacion`, así que Kuma los alcanza por su nombre, igual que a `web` y `mailpit`.

### 8.1 Cambios en el compose.yml

| Servicio | Imagen | Volumen | Puerto publicado |
|---|---|---|---|
| postgres | postgres:17 | `postgres-data` | Ninguno |
| mongodb | mongo:8 | `mongo-data` | Ninguno |
| minio | pgsty/minio:latest | `minio-data` | 9001 (consola web, solo 127.0.0.1) |

Algunas decisiones:

- **Credenciales en `.env`.** El `compose.yml` solo tiene variables (`${POSTGRES_PASSWORD}`, etc.). Las contraseñas reales están en un `.env` que no se sube; en el repo dejo `.env.example` con valores de ejemplo.
- **Sin puertos de más.** PostgreSQL y MongoDB no publican ningún puerto: yo entro con `docker compose exec` y Kuma llega por la red interna. De MinIO solo publico la consola (9001); la API (9000) se queda dentro de la red.
- **Imagen de MinIO.** La imagen oficial `minio/minio` dejó de publicarse en Docker Hub en octubre de 2025, así que uso `pgsty/minio`, una compilación del mismo código que trae la consola y el cliente `mc`.
- **`postgres:17` fijo.** A partir de la 18 cambia la ruta donde guarda los datos y el volumen montado en `/var/lib/postgresql/data` dejaría de servir.

Un detalle que vi al volver a arrancar el equipo: solo se levantó Uptime Kuma, porque es el único con `restart: unless-stopped`. `web` y `mailpit` aparecían caídos en el panel hasta el siguiente `docker compose up -d`.

```bash
docker compose up -d
docker compose ps
```

![Seis contenedores funcionando](capturas/11-docker-compose-ps.png)

### 8.2 Comprobaciones

**MinIO.** Desde la consola (`http://localhost:9001`) creé el bucket `evidencias` y subí `prueba.txt`.

![Bucket con el archivo](capturas/12-minio-bucket-archivo.png)

**MongoDB y PostgreSQL**, desde la terminal:

```bash
docker compose exec mongodb sh -c 'mongosh -u "$MONGO_INITDB_ROOT_USERNAME" -p "$MONGO_INITDB_ROOT_PASSWORD" --authenticationDatabase admin --quiet --eval "db.runCommand({ ping: 1 })"'
docker compose exec postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -c "SELECT 1;"'
```

MongoDB responde `{ ok: 1 }` y PostgreSQL devuelve una fila con el valor `1`. Las variables van entre comillas simples para que se lean dentro del contenedor y la contraseña no quede en el historial.

![MongoDB y PostgreSQL](capturas/12a-mongodb-postgres.png)

### 8.3 Monitores

| Monitor | Tipo | Destino | Intervalo |
|---|---|---|---|
| MinIO | HTTP(s) | `http://minio:9000/minio/health/live` | 30 s |
| MongoDB | MongoDB | `mongodb://mongoadmin:***@mongodb:27017/?authSource=admin`, comando `{ "ping": 1 }` | 30 s |
| PostgreSQL | PostgreSQL | `postgres://pgadmin:***@postgres:5432/cloudservices`, consulta `SELECT 1` | 30 s |

Para MinIO uso su endpoint de salud en vez de un monitor TCP: así compruebo que la API responde y no solo que el puerto está abierto. Los monitores de MongoDB y PostgreSQL inician sesión y lanzan una consulta, que es lo mismo que hice a mano en el apartado anterior.

Los tres llevan la etiqueta nueva **Data Services** (verde) y están en un grupo con el mismo nombre en la página de estado `cloudservices`.

![Panel filtrado por Data Services](capturas/13-panel-data-services.png)
![Grupo Data Services en la página de estado](capturas/13a-pagina-estado-data-services.png)

### 8.4 Alertas con ntfy

Para el segundo canal de avisos elegí ntfy porque no hace falta crear cuenta ni bot. Notificación «Alertas Data Services (ntfy)»: servidor `https://ntfy.sh`, un tema propio y prioridad 5. Va asociada al monitor *PostgreSQL*. Los mensajes se pueden seguir desde la web de ntfy o desde la app del móvil, suscribiéndose al mismo tema.

Primero el mensaje de prueba:

![Mensaje de prueba en ntfy](capturas/14a-ntfy-prueba.png)

### 8.5 Caída controlada y recuperación

Paré PostgreSQL a propósito:

```bash
docker compose stop postgres
```

Kuma lo marcó como **Caído** en el siguiente chequeo (`connect EHOSTUNREACH 172.19.0.5:5432`) y llegó el aviso a ntfy a las 11:45.

![PostgreSQL caído](capturas/14b-postgres-caido.png)

Lo volví a arrancar con `docker compose start postgres` dos minutos después (11:44:45 parada, 11:46:45 arranque), comprobé otra vez `SELECT 1` y el monitor volvió a **Funcional**, con su aviso de recuperación a las 11:46.

![Parada y arranque desde la terminal](capturas/14d-postgres-terminal.png)

![PostgreSQL recuperado](capturas/14c-postgres-recuperado.png)
![Avisos de caída y recuperación en ntfy](capturas/14-ntfy-caida-recuperacion.png)

Usé `stop` y no `kill` para que fuera una parada limpia. Y como lo paré yo, `restart: unless-stopped` no lo vuelve a levantar por su cuenta.

### 8.6 Persistencia de MinIO

```bash
docker compose up -d --force-recreate minio
docker compose exec minio sh -c 'mc alias set local http://localhost:9000 "$MINIO_ROOT_USER" "$MINIO_ROOT_PASSWORD" && mc ls local/evidencias'
```

`--force-recreate` borra el contenedor y crea uno nuevo, pero no toca el volumen `minio-data`. En la consola se ve que el servidor llevaba menos de un minuto encendido y seguía habiendo 1 bucket y 1 objeto. `prueba.txt` sigue ahí con su hora de subida original (11:43). Lo que sí se pierde es la configuración de `mc` (el alias), porque vivía dentro del contenedor viejo; por eso hay que volver a hacer `mc alias set`.

![MinIO recién recreado](capturas/15a-minio-recreado.png)
![El archivo sigue en el bucket](capturas/15-minio-persistencia.png)
![Comprobación desde la terminal](capturas/15b-minio-terminal.png)

### 8.7 Reto extra (CloudBeaver)

CloudBeaver está añadido al `compose.yml` con el perfil `extra`, así que no arranca con un `docker compose up -d` normal. Esta parte es opcional y no la he completado.

## Conclusiones

_Pendiente._
