EXPLAIN (ANALYZE, BUFFERS)
SELECT *
FROM ventas
WHERE EXTRACT(YEAR FROM fecha_venta) = 2025
AND EXTRACT(MONTH FROM fecha_venta) = 1;

EXPLAIN (ANALYZE, BUFFERS)
SELECT id, idcliente, fecha_venta, importe
FROM ventas
WHERE fecha_venta >= DATE '2025-01-01'
AND fecha_venta < DATE '2025-02-01';

ANALYZE ventas;

select * from ventas;


CREATE INDEX idx_ventas_cliente ON ventas(idcliente);

CREATE INDEX idx_ventas_estado_fecha ON ventas(estado, fecha_venta);

CREATE INDEX idx_ventas_cliente ON ventas (idcliente);

EXPLAIN (ANALYZE, BUFFERS)
SELECT id, idcliente, fecha_venta, importe
FROM ventas
WHERE idcliente = 101;


EXPLAIN (ANALYZE, BUFFERS)
SELECT id, idcliente, fecha_venta, importe
FROM ventas
WHERE estado = 'Pagada'
  AND fecha_venta >= DATE '2026-01-01'
  AND fecha_venta < DATE '2026-02-01';

CREATE TEMP TABLE ventas_prueba_43 AS
SELECT * FROM ventas;

BEGIN;

EXPLAIN (ANALYZE, BUFFERS)
INSERT INTO ventas_prueba_43
    (id, idcliente, fecha_venta, importe, estado, ciudad)
SELECT
    (SELECT MAX(id) FROM ventas_prueba_43) + n,
    3000 + n,
    DATE '2026-03-01' + (n % 28),
    100.00,
    CASE WHEN n % 2 = 0 THEN 'Pagada' ELSE 'Pendiente' END,
    'Culiacan'
FROM generate_series(1, 1000) AS s(n);

ROLLBACK;



CREATE INDEX idx_prueba_cliente
    ON ventas_prueba_43 (idcliente);

CREATE INDEX idx_prueba_estado_fecha
    ON ventas_prueba_43 (estado, fecha_venta);

ANALYZE ventas_prueba_43;


CREATE INDEX IF NOT EXISTS idx_prueba_cliente
    ON ventas_prueba_43 (idcliente);

CREATE INDEX IF NOT EXISTS idx_prueba_estado_fecha
    ON ventas_prueba_43 (estado, fecha_venta);

ANALYZE ventas_prueba_43;


REINDEX INDEX idx_ventas_cliente;




BEGIN;
SET TRANSACTION ISOLATION LEVEL REPEATABLE READ;
SELECT * FROM ventas WHERE idcliente=101;
COMMIT;

SELECT pid, wait_event_type, wait_event, state, query
FROM pg_stat_activity WHERE wait_event_type='Lock';


BEGIN;
SELECT id FROM ventas WHERE id = 1 FOR UPDATE;

BEGIN;
UPDATE ventas SET importe = importe + 1 WHERE id = 1;

SELECT pid, wait_event_type, wait_event, state, query
FROM pg_stat_activity
WHERE datname = current_database()
  AND wait_event_type = 'Lock';


-- LABORATORIO 4.4 ADAPTADO A POSTGRESQL
-- Ejecutar esta seccion en un Query Tool nuevo despues de cerrar cualquier
-- transaccion pendiente de las pruebas de concurrencia.

-- 16. Reutilizar el indice compuesto creado en 4.3 y probar filtro/orden.
CREATE INDEX IF NOT EXISTS idx_ventas_estado_fecha
    ON ventas (estado, fecha_venta);

ANALYZE ventas;

EXPLAIN (ANALYZE, BUFFERS)
SELECT id, idcliente, fecha_venta, importe
FROM ventas
WHERE estado = 'Pagada'
  AND fecha_venta >= DATE '2026-01-01'
  AND fecha_venta < DATE '2026-02-01'
ORDER BY fecha_venta DESC
LIMIT 20;

-- 17. Agregar ventas por cliente; equivalente relacional al pipeline.
EXPLAIN (ANALYZE, BUFFERS)
SELECT idcliente,
       COUNT(*) AS cantidad_ventas,
       SUM(importe) AS total_importe
FROM ventas
GROUP BY idcliente
ORDER BY total_importe DESC
LIMIT 10;

-- 18. Comparar un modelo referenciado con uno desnormalizado.

CREATE TEMP TABLE clientes_demo_44 AS
SELECT DISTINCT
       idcliente,
       'Cliente ' || idcliente::TEXT AS nombre_cliente
FROM ventas;

ALTER TABLE clientes_demo_44
    ADD PRIMARY KEY (idcliente);

CREATE TEMP TABLE ventas_referenciadas_demo_44 AS
SELECT id, idcliente, fecha_venta, estado, importe, ciudad
FROM ventas;

ALTER TABLE ventas_referenciadas_demo_44
    ADD PRIMARY KEY (id);

-- idcliente funciona como referencia a clientes_demo_44 en esta demostracion.
-- En un esquema permanente se declararia ademas la FOREIGN KEY correspondiente.
CREATE INDEX idx_ventas_ref_demo_cliente
    ON ventas_referenciadas_demo_44 (idcliente);

CREATE TEMP TABLE ventas_desnormalizadas_demo_44 AS
SELECT v.id,
       v.idcliente,
       c.nombre_cliente,
       v.fecha_venta,
       v.estado,
       v.importe,
       v.ciudad
FROM ventas AS v
JOIN clientes_demo_44 AS c USING (idcliente);

ALTER TABLE ventas_desnormalizadas_demo_44
    ADD PRIMARY KEY (id);

CREATE INDEX idx_ventas_desnorm_demo_cliente
    ON ventas_desnormalizadas_demo_44 (idcliente);

-- Consulta del modelo referenciado: requiere JOIN.
EXPLAIN (ANALYZE, BUFFERS)
SELECT c.nombre_cliente, v.fecha_venta, v.importe
FROM ventas_referenciadas_demo_44 AS v
JOIN clientes_demo_44 AS c USING (idcliente)
WHERE v.idcliente = 101
ORDER BY v.fecha_venta DESC;

-- Consulta del modelo desnormalizado: nombre incluido en cada venta.
EXPLAIN (ANALYZE, BUFFERS)
SELECT nombre_cliente, fecha_venta, importe
FROM ventas_desnormalizadas_demo_44
WHERE idcliente = 101
ORDER BY fecha_venta DESC;
--aqui
ROLLBACK;

BEGIN;
SELECT id FROM ventas WHERE id = 1 FOR UPDATE;

BEGIN;
UPDATE ventas SET importe = importe + 1 WHERE id = 1;

SELECT pid, wait_event_type, wait_event, state, query
FROM pg_stat_activity
WHERE datname = current_database()
  AND wait_event_type = 'Lock';
