REINDEX INDEX idx_ventas_cliente;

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

EXPLAIN (ANALYZE, BUFFERS)
SELECT idcliente,
       COUNT(*) AS cantidad_ventas,
       SUM(importe) AS total_importe
FROM ventas
GROUP BY idcliente
ORDER BY total_importe DESC
LIMIT 10;

CREATE TEMP TABLE clientes_demo_44 AS
SELECT DISTINCT idcliente,
       'Cliente ' || idcliente::TEXT AS nombre_cliente
FROM ventas;

ALTER TABLE clientes_demo_44
    ADD PRIMARY KEY (idcliente);

CREATE TEMP TABLE ventas_referenciadas_demo_44 AS
SELECT id, idcliente, fecha_venta, estado, importe, ciudad
FROM ventas;

ALTER TABLE ventas_referenciadas_demo_44
    ADD PRIMARY KEY (id);

CREATE INDEX idx_ventas_ref_demo_cliente
    ON ventas_referenciadas_demo_44 (idcliente);

CREATE TEMP TABLE ventas_desnormalizadas_demo_44 AS
SELECT v.id, v.idcliente, c.nombre_cliente,
       v.fecha_venta, v.estado, v.importe, v.ciudad
FROM ventas AS v
JOIN clientes_demo_44 AS c USING (idcliente);

ALTER TABLE ventas_desnormalizadas_demo_44
    ADD PRIMARY KEY (id);

CREATE INDEX idx_ventas_desnorm_demo_cliente
    ON ventas_desnormalizadas_demo_44 (idcliente);

EXPLAIN (ANALYZE, BUFFERS)
SELECT c.nombre_cliente, v.fecha_venta, v.importe
FROM ventas_referenciadas_demo_44 AS v
JOIN clientes_demo_44 AS c USING (idcliente)
WHERE v.idcliente = 101
ORDER BY v.fecha_venta DESC;

EXPLAIN (ANALYZE, BUFFERS)
SELECT nombre_cliente, fecha_venta, importe
FROM ventas_desnormalizadas_demo_44
WHERE idcliente = 101
ORDER BY fecha_venta DESC;