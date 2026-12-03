# Centro de monitorización de servicios con Uptime Kuma

Práctica de 2.º de ASIR. La idea es montar un centro de monitorización pequeño para una empresa inventada, CloudServices S.L., usando Uptime Kuma. Vigilo servicios internos (NGINX y Mailpit, los dos en Docker) y algunos externos (DNS, example.com y Wikipedia).

En la segunda parte (apartado 8) lo amplío con tres servicios de datos: MinIO, MongoDB y PostgreSQL.

Lo hice en WSL (Ubuntu) con Docker 29.9.2 y Docker Compose v5.6.1.

## Estructura

```
uptime-kuma-monitorizacion/
├── compose.yml
├── .env.example     # plantilla de contraseñas (el .env de verdad no se sube)
├── web/
│   ├── index.html   # portal corporativo
│   └── salud.html   # página con la palabra clave SERVICIO_OK
└── capturas/
```

## 1. Infraestructura

El compose.yml levanta tres servicios, todos en la red monitorizacion (de tipo bridge). Los puertos los publico solo en 127.0.0.1, así solo se puede entrar desde mi ordenador:

- uptime-kuma: imagen louislam/uptime-kuma:2.5.11, puerto 3001. Guarda los datos en el volumen kuma-data (en /app/data) y tiene restart: unless-stopped para que se levante solo.
- web: imagen nginx:stable-alpine, puerto 8080 que va al 80 del contenedor. La carpeta web está montada en solo lectura (:ro) y tiene restart: "no".
- mailpit: imagen ghcr.io/axllent/mailpit:v1.33.1, puerto 8025 para la web. El SMTP (1025) no lo publico, solo se puede usar desde la red interna.

```bash
docker compose up -d
docker compose ps
```

![compose.yml](capturas/01-compose-yml.png)
![docker compose ps](capturas/02-docker-compose-ps.png)

Luego abrí las tres cosas en el navegador: el portal en localhost:8080, Mailpit en localhost:8025 y el asistente del principio de Kuma, donde elegí SQLite como base de datos.

![Portal](capturas/02c-portal-web-8080.png)
![Mailpit](capturas/02d-mailpit-8025.png)
![Asistente Kuma](capturas/02b-kuma-asistente-sqlite.png)

## 2. Monitores

Estos son los monitores que creé:

- Portal corporativo: HTTP(s) a http://web:80/, cada 30 segundos
- Servidor web-TCP: TCP Port a web:80, cada 30 segundos
- Portal - Comprobación funcional: HTTP(s) con palabra clave a http://web/salud.html, buscando SERVICIO_OK, cada 30 segundos
- Correo interno - SMTP: TCP Port a mailpit:1025, cada 60 segundos
- example.com (DNS): DNS de tipo A para example.com usando 1.1.1.1, cada 60 segundos
- Web externa - Example: HTTP(s) a https://example.com/, cada 120 segundos
- wikipedia (opcional): HTTP(s) a https://www.wikipedia.org/

En los monitores internos puse el nombre del servicio (web, mailpit) y no localhost. Kuma está dentro de su propio contenedor, así que localhost sería él mismo; a los demás los encuentra por el DNS interno de Docker.

![Panel de monitores](capturas/03-panel-monitores.png)

### Prueba de la palabra clave

Cambié SERVICIO_OK por SERVICIO_ERROR en salud.html. El monitor de palabra clave se puso en Caído ("200 - OK, but keyword is not in…"), pero el HTTP normal seguía en verde. O sea, el servidor contestaba, pero lo que devolvía no era lo que tenía que ser. Cuando volví a poner el texto bien, volvió a Funcional.

![SERVICIO_ERROR](capturas/03d-salud-servicio-error.png)
![Monitor caído](capturas/03e-palabra-clave-caido.png)
![Recuperado](capturas/03g-palabra-clave-recuperado.png)

### Certificado TLS

En el monitor HTTPS de example.com se ve cuándo caduca el certificado (2027-02-23, quedaban 87 días) y también el dominio.

![Certificado](capturas/03j-monitor-https-example-certificado.png)

### Etiquetas

Creé dos etiquetas: Servicios internos y Servicios externos.

![Etiquetas](capturas/04-etiquetas.png)

## 3. Alertas con Mailpit

Creé una notificación SMTP que se llama "Avisos del equipo de sistemas". Usa el servidor mailpit en el puerto 1025, sin TLS ni usuario, y manda los correos de monitor@laboratorio.test a tecnico@laboratorio.test. La asocié al monitor Portal corporativo.

Primero mandé el correo de prueba. Después paré la web con docker compose stop web y llegó el aviso de caída (connect EHOSTUNREACH 172.19.0.3:80).

![Correo de prueba](capturas/05a-mailpit-correo-prueba.png)
![Aviso de caída](capturas/05-mailpit-aviso-caida.png)

## 4. Página de estado

La página de estado tiene el slug cloudservices (http://localhost:3001/status/cloudservices). Le puse un grupo para los servicios internos y otro para los externos que uso de referencia.

![Página de estado](capturas/06-pagina-estado.png)

## 5. Incidencia

Con el servidor web parado publiqué la incidencia "Incidencia en el portal corporativo", con el estilo de advertencia. Cuando volví a levantar NGINX la di por resuelta.

![Crear incidencia](capturas/07b-crear-incidencia.png)
![Incidencia publicada](capturas/07-incidencia-publicada.png)

## 6. Mantenimiento

Programé una ventana de mantenimiento única, "Actualización del portal corporativo", para el monitor Portal corporativo, con la zona horaria Europe/Madrid.

![Mantenimiento programado](capturas/08a-mantenimiento-programado.png)
![Página de estado en mantenimiento](capturas/08-pagina-estado-mantenimiento.png)
![Monitor en azul](capturas/09-dashboard-mantenimiento-azul.png)

Paré web durante la ventana. Portal corporativo se quedó en azul (mantenimiento), pero Servidor web-TCP y Portal - Comprobación funcional sí salieron caídos, porque esos dos no los había metido en el mantenimiento.

![Web parado durante el mantenimiento](capturas/09b-web-parado-durante-mantenimiento.png)

## 7. Finalización

Al final dejé todos los monitores funcionando otra vez y sin ningún mantenimiento activo.

![Servicios restaurados](capturas/10-servicios-restaurados.png)

Para pararlo todo sin perder la configuración: docker compose down (el volumen kuma-data no se borra). Para volver a arrancarlo: docker compose up -d.

## 8. Ampliación: Data Services

En esta parte había que añadir tres servicios de datos a lo que ya tenía montado:

- MinIO, que sirve para guardar archivos (es almacenamiento de objetos, parecido a S3 de Amazon)
- MongoDB, una base de datos NoSQL que guarda documentos tipo JSON
- PostgreSQL, una base de datos relacional de las normales, con tablas

Los metí en la misma red que los demás (monitorizacion), así Uptime Kuma los encuentra por el nombre igual que hacía con web y mailpit.

### 8.1 Cambios en el compose.yml

Añadí tres servicios nuevos al compose.yml, cada uno con su volumen para que los datos no se pierdan:

- postgres, con la imagen postgres:17 y el volumen postgres-data
- mongodb, con la imagen mongo:8 y el volumen mongo-data
- minio, con la imagen pgsty/minio y el volumen minio-data

Las contraseñas no están en el compose, están en un archivo .env que no subo a GitHub. En el repo dejo un .env.example con contraseñas de ejemplo para que se vea qué variables hacen falta.

El enunciado decía que no abriera puertos que no hicieran falta, así que las dos bases de datos no tienen ningún puerto abierto hacia fuera. Para entrar uso docker compose exec, y Uptime Kuma llega a ellas por la red interna. De MinIO solo abrí el 9001, que es la consola web, para poder entrar desde el navegador de Windows.

Algunas cosas que me encontré por el camino:

- La imagen oficial minio/minio ya no está en Docker Hub (la quitaron en octubre de 2025), así que usé pgsty/minio, que es el mismo programa compilado por otra gente y además trae la consola.
- Puse postgres:17 y no la última porque en la 18 cambia la carpeta donde guarda los datos y con el volumen como lo tengo no funcionaría.
- Se fue la luz a mitad de la práctica y al volver solo arrancó Uptime Kuma, porque es el único que tiene restart: unless-stopped. Web y mailpit salían caídos en el panel hasta que hice otra vez el docker compose up -d.

```bash
docker compose up -d
docker compose ps
```

Aquí se ven los seis contenedores funcionando:

![Seis contenedores funcionando](capturas/11-docker-compose-ps.png)

### 8.2 Comprobar que funcionan

MinIO lo probé desde la consola web (http://localhost:9001): creé un bucket que se llama evidencias y subí un archivo prueba.txt.

![Bucket con el archivo](capturas/12-minio-bucket-archivo.png)

MongoDB y PostgreSQL los comprobé desde la terminal:

```bash
docker compose exec mongodb sh -c 'mongosh -u "$MONGO_INITDB_ROOT_USERNAME" -p "$MONGO_INITDB_ROOT_PASSWORD" --authenticationDatabase admin --quiet --eval "db.runCommand({ ping: 1 })"'
docker compose exec postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -c "SELECT 1;"'
```

MongoDB contesta { ok: 1 } y PostgreSQL devuelve un 1, así que los dos van bien. Puse las comillas simples para que las variables se lean dentro del contenedor y no tener que escribir la contraseña.

![MongoDB y PostgreSQL](capturas/12a-mongodb-postgres.png)

### 8.3 Monitores en Uptime Kuma

Creé un monitor para cada servicio, los tres comprobando cada 30 segundos:

- MinIO: tipo HTTP(s) con la URL http://minio:9000/minio/health/live, que es la página de salud de MinIO
- MongoDB: tipo MongoDB, con la cadena de conexión al contenedor mongodb y el comando { "ping": 1 }
- PostgreSQL: tipo PostgreSQL, con la cadena de conexión al contenedor postgres y la consulta SELECT 1

No usé monitores TCP porque con TCP solo sabes que el puerto está abierto. Así compruebo que de verdad responden.

Después creé la etiqueta Data Services (en verde), se la puse a los tres, y en la página de estado añadí un grupo Data Services con los tres monitores.

![Panel filtrado por Data Services](capturas/13-panel-data-services.png)
![Grupo Data Services en la página de estado](capturas/13a-pagina-estado-data-services.png)

### 8.4 Alertas con ntfy

Como segundo canal de avisos (aparte del correo de Mailpit) usé ntfy, porque no hay que registrarse ni crear ningún bot. En Uptime Kuma creé la notificación "Alertas Data Services (ntfy)" con el servidor https://ntfy.sh y un tema propio, y la asocié al monitor de PostgreSQL. Los mensajes se ven en la web de ntfy o en la app del móvil si te suscribes al mismo tema.

Primero mandé un mensaje de prueba para ver que llegaba:

![Mensaje de prueba en ntfy](capturas/14a-ntfy-prueba.png)

### 8.5 Tirar PostgreSQL y recuperarlo

Para probar las alertas paré PostgreSQL a propósito:

```bash
docker compose stop postgres
```

Uptime Kuma lo detectó enseguida y lo puso en rojo (connect EHOSTUNREACH 172.19.0.5:5432), y me llegó el aviso a ntfy.

![PostgreSQL caído](capturas/14b-postgres-caido.png)

A los dos minutos lo volví a arrancar con docker compose start postgres (lo paré a las 11:44:45 y lo arranqué a las 11:46:45), comprobé otra vez el SELECT 1 y el monitor volvió a verde. También llegó el aviso de que se había recuperado.

![Parada y arranque desde la terminal](capturas/14d-postgres-terminal.png)
![PostgreSQL recuperado](capturas/14c-postgres-recuperado.png)
![Avisos de caída y recuperación en ntfy](capturas/14-ntfy-caida-recuperacion.png)

Usé stop y no kill para que se parara bien. Y como lo paré yo, el restart: unless-stopped no lo vuelve a encender solo.

### 8.6 Persistencia de MinIO

Lo último era recrear el contenedor de MinIO sin borrar el volumen y ver si el archivo seguía ahí:

```bash
docker compose up -d --force-recreate minio
docker compose exec minio sh -c 'mc alias set local http://localhost:9000 "$MINIO_ROOT_USER" "$MINIO_ROOT_PASSWORD" && mc ls local/evidencias'
```

El --force-recreate borra el contenedor y crea uno nuevo, pero el volumen minio-data no lo toca. En la terminal se ve que el ID del contenedor cambia y que prueba.txt sigue ahí. En la consola de MinIO sale que el servidor llevaba menos de un minuto encendido pero seguía teniendo 1 bucket y 1 objeto.

Lo que sí se pierde es el alias de mc, porque estaba guardado dentro del contenedor viejo. Por eso hay que hacer otra vez el mc alias set.

![Comprobación desde la terminal](capturas/15b-minio-terminal.png)
![MinIO recién recreado](capturas/15a-minio-recreado.png)
![El archivo sigue en el bucket](capturas/15-minio-persistencia.png)

### 8.7 Reto extra: CloudBeaver

CloudBeaver es una web para administrar bases de datos desde el navegador. Ya lo tenía metido en el compose.yml, pero con el perfil extra, para que no arrancara con un docker compose up -d normal (así en la captura de antes salen justo los seis contenedores). Para levantarlo:

```bash
docker compose --profile extra up -d
```

Entré desde el navegador de Windows en http://localhost:8978. La primera vez sale un asistente donde creas el usuario administrador, y después ya puedes crear conexiones.

Creé una conexión a PostgreSQL poniendo como host postgres (el nombre del contenedor), el puerto 5432, la base de datos cloudservices y el usuario del .env. Al probarla salía "Conexión establecida" con PostgreSQL 17.12. Luego abrí el editor SQL y ejecuté una consulta sencilla:

```sql
SELECT current_database(), version();
```

![CloudBeaver conectado a PostgreSQL](capturas/16-cloudbeaver-postgres.png)

Con MongoDB no se puede. El enunciado dice que la conexión a MongoDB se haga "si la edición y los controladores disponibles lo permiten", y en este caso no lo permiten: la versión gratis de CloudBeaver (Community) no trae el controlador de MongoDB, por lo que he visto solo está en las versiones de pago. Si buscas "mongo" al crear una conexión no sale nada.

![Sin controlador de MongoDB](capturas/16b-cloudbeaver-sin-mongodb.png)

Por último añadí un monitor HTTP(s) en Uptime Kuma a http://cloudbeaver:8978, cada 30 segundos, y salió en verde.

![Monitor de CloudBeaver](capturas/16a-cloudbeaver-monitor.png)

## Conclusiones

_Pendiente._
