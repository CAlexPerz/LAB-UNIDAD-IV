SELECT pid, now()-query_start AS duracion, state, query
FROM pg_stat_activity
WHERE state <> 'idle'
ORDER BY duracion DESC;

EXPLAIN (ANALYZE, BUFFERS)
SELECT * FROM ventas WHERE estado='pagada' AND idcliente=101;

ANALYZE ventas;
SELECT relname, n_live_tup, last_analyze, last_autoanalyze
FROM pg_stat_user_tables WHERE relname='ventas';

SELECT * FROM ventas WHERE DATE(fecha_venta) = DATE '2026-01-10';

SELECT id, idcliente, importe FROM ventas
WHERE fecha_venta >= TIMESTAMP '2026-01-10 00:00:00'
  AND fecha_venta <  TIMESTAMP '2026-01-11 00:00:00';

SELECT id, fecha_venta, importe FROM ventas
WHERE id > 1000 ORDER BY id LIMIT 100;



