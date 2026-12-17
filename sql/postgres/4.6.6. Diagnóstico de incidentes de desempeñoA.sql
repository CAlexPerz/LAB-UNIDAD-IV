SELECT now() AS hora, current_database() AS base, version();

SELECT pg_size_pretty(pg_database_size(current_database())) AS tamano_base;

SELECT pg_sleep(20);

SELECT indexname, indexdef
FROM pg_indexes
WHERE tablename = 'ventas';

EXPLAIN (ANALYZE, BUFFERS)
SELECT id, idcliente, fecha_venta, importe
FROM ventas
WHERE estado = 'Pagada'
  AND EXTRACT(YEAR FROM fecha_venta) = 2026
  AND EXTRACT(MONTH FROM fecha_venta) = 1;