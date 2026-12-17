VACUUM (VERBOSE, ANALYZE) ventas;
COMMIT;
ROLLBACK;

SELECT current_database() AS base,
       version() AS version_postgresql,
       pg_size_pretty(pg_database_size(current_database())) AS tamano_base,
       pg_size_pretty(pg_total_relation_size('public.ventas')) AS tamano_ventas,
       pg_size_pretty(pg_indexes_size('public.ventas')) AS tamano_indices;

SELECT COALESCE(state, 'sin estado') AS estado,
       COUNT(*) AS conexiones
FROM pg_stat_activity
WHERE datname = current_database()
GROUP BY state
ORDER BY estado;

SELECT xact_commit,
       xact_rollback,
       tup_returned,
       tup_fetched,
       tup_inserted,
       tup_updated,
       tup_deleted
FROM pg_stat_database
WHERE datname = current_database();

SELECT pid,
       now() - query_start AS duracion,
       state,
       wait_event_type,
       wait_event,
       query
FROM pg_stat_activity
WHERE datname = current_database()
  AND state <> 'idle'
  AND pid <> pg_backend_pid()
ORDER BY query_start;

SELECT pg_sleep(20);