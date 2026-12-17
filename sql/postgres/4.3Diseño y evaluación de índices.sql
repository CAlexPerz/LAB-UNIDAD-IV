CREATE INDEX idx_ventas_cliente ON ventas(idcliente);

CREATE INDEX idx_ventas_estado_fecha ON ventas(estado, fecha_venta);

ANALYZE ventas;

BEGIN;
DROP INDEX IF EXISTS idx_ventas_cliente;
DROP INDEX IF EXISTS idx_ventas_estado_fecha;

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

CREATE INDEX idx_ventas_cliente
    ON ventas (idcliente);

CREATE INDEX idx_ventas_estado_fecha
    ON ventas (estado, fecha_venta);

ANALYZE ventas;

COMMIT;
ROLLBACK;