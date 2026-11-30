# Centro de monitorización de servicios con Uptime Kuma

Práctica de 2.º ASIR. Montaje de un pequeño centro de monitorización para la empresa ficticia **CloudServices S.L.** con Uptime Kuma, supervisando servicios internos (NGINX y Mailpit en Docker) y servicios externos (DNS, example.com y Wikipedia).

Entorno: WSL (Ubuntu) con Docker 29.9.2 y Docker Compose v5.6.1.

## Estructura

```
uptime-kuma-monitorizacion/
├── compose.yml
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

## Conclusiones

_Pendiente._
