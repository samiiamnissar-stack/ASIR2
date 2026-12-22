CREATE TABLE incidencias (
    id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    inicio TIMESTAMPTZ NOT NULL,
    fin TIMESTAMPTZ,
    servicio VARCHAR(100) NOT NULL,
    causa TEXT NOT NULL,
    CHECK (fin IS NULL OR fin >= inicio)
);

-- Datos de ejemplo del enunciado
INSERT INTO incidencias (inicio, fin, servicio, causa) VALUES
    ('2026-11-04 03:15:00+01', '2026-11-04 04:02:00+01', 'pasarela-pagos', 'Timeout en la conexión con el proveedor externo de tarjetas durante el pico de tráfico nocturno.'),
    ('2026-11-12 09:40:00+01', '2026-11-12 10:18:00+01', 'auth-service', 'Caducidad prematura de claves de firma JWT tras rotación automática de certificados.'),
    ('2026-11-19 14:05:00+01', '2026-11-19 16:50:00+01', 'bd-analitica', 'Saturación de IOPS en el volumen de almacenamiento por una consulta sin índice sobre histórico.'),
    ('2026-11-27 22:10:00+01', '2026-11-27 22:24:00+01', 'api-notificaciones', 'Cola de mensajes retenida por límite de tasa (rate limit) en el servidor SMTP.'),
    ('2026-12-03 08:55:00+01', '2026-12-03 09:31:00+01', 'cdn-estaticos', 'Error 502 intermitente en nodos de borde tras despliegue de nueva regla de caché.'),
    ('2026-12-08 17:20:00+01', '2026-12-08 18:05:00+01', 'buscador-catalogo', 'Reindexación pesada que elevó el uso de memoria heap por encima del 90 % en dos nodos.'),
    ('2026-12-12 05:45:00+01', NULL, 'worker-facturacion', 'Reintentos continuos por latencia elevada en el servicio de firma electrónica; en investigación.');
