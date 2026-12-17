# Diagnóstico de incidentes de desempeño · PostgreSQL

## Alcance y escenario

Esta evidencia cubre el procedimiento **4.6.6, Diagnóstico de incidentes de desempeño**, aplicado a PostgreSQL en pgAdmin 4 y a la base de práctica `bdventas`. Se reprodujo una espera controlada con `pg_sleep(20)` y se compararon dos formas equivalentes de filtrar ventas pagadas de enero de 2026: funciones sobre `fecha_venta` y un rango semiabierto.

Los bloques ejecutados están en los scripts [sesión A](../../sql/postgres/4.6.6.%20Diagn%C3%B3stico%20de%20incidentes%20de%20desempe%C3%B1oA.sql) y [sesión B](../../sql/postgres/4.6.6.%20Diagn%C3%B3stico%20de%20incidentes%20de%20desempe%C3%B1oB.sql).

La espera con `pg_sleep` sirve para comprobar el monitoreo de una sesión; no simula saturación de CPU ni constituye por sí misma una falla del servidor.

## 25. Impacto, inicio y alcance

- **Escenario reproducido:** consulta controlada que espera 20 segundos.
- **Alcance:** una sesión conectada a `bdventas`; no se modificaron ventas para simular la espera.
- **Impacto esperado de la prueba:** retraso solo en la consulta de prueba.
- **Inicio y duración:** la captura registra `pg_sleep(20)` activa aproximadamente 13.7 segundos después de iniciarse. La prueba estaba en curso cuando se tomó la captura.

## 26. Disponibilidad y recursos observados

Las consultas de diagnóstico respondieron correctamente en pgAdmin. La captura registra:

- Base de datos: `bdventas`.
- Versión del motor: PostgreSQL 19.0 en Ubuntu.
- Tamaño de la base: 24 MB.

Estas comprobaciones confirman que el servidor respondió en el momento de la prueba; no son una medición exhaustiva de CPU, memoria o I/O del sistema operativo.

## 27. Sesiones y esperas

La consulta de monitoreo ejecutada fue:

```sql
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
```

La captura mostró:

1. `SELECT pg_sleep(20)` en estado `active`, con `wait_event_type = Timeout` y `wait_event = PgSleep`, correspondiente a la espera simulada.
2. Otra sesión con `UPDATE ventas ... WHERE id = 1` en estado `idle in transaction`, esperando `ClientRead` y con una duración aproximada de 24 minutos. Esta sesión es un hallazgo aparte de la reproducción y puede conservar una transacción abierta. Debe revisarse en la pestaña que la inició y finalizarse con `COMMIT` o `ROLLBACK` según corresponda; no se recomienda terminarla desde otra sesión sin confirmar su propietario y propósito.

## 28. Cambios e índices revisados

Se consultó `pg_indexes` para la tabla `ventas`. La captura confirma:

- `ventas_pkey`, índice único de la clave primaria `id`.
- `idx_ventas_cliente` sobre `idcliente`.
- `idx_ventas_estado_fecha` sobre `(estado, fecha_venta)`.

No se identifica en las capturas un cambio reciente de despliegue o configuración; el análisis se concentra en la forma del predicado de fecha y en los índices existentes.

## 29. Reproducción y comparación de planes

Se ejecutaron dos consultas con los mismos campos, estado y periodo:

### Filtro aplicando funciones a la fecha

```sql
EXPLAIN (ANALYZE, BUFFERS)
SELECT id, idcliente, fecha_venta, importe
FROM ventas
WHERE estado = 'Pagada'
  AND EXTRACT(YEAR FROM fecha_venta) = 2026
  AND EXTRACT(MONTH FROM fecha_venta) = 1;
```

### Filtro por rango semiabierto

```sql
EXPLAIN (ANALYZE, BUFFERS)
SELECT id, idcliente, fecha_venta, importe
FROM ventas
WHERE estado = 'Pagada'
  AND fecha_venta >= DATE '2026-01-01'
  AND fecha_venta < DATE '2026-02-01';
```

| Observación | Filtro con `EXTRACT` | Filtro por rango |
|---|---:|---:|
| Filas devueltas | 1,123 | 1,123 |
| Estimación de filas del plan | 1 | 1,062 |
| Uso del índice compuesto | Índice aplicado al estado; las funciones aparecen como filtro posterior | Estado y límites de fecha aparecen en la condición del `Bitmap Index Scan` |
| Heap blocks | 422 | 387 |
| Buffers compartidos observados | 429 hits, 19 read, 2 dirtied | 390 hits; además, 3 hits en el nodo del índice |
| Tiempo observado en el nodo superior | 25.940–39.881 ms | 0.150–1.250 ms |

En la consulta con `EXTRACT`, el plan indica 23,906 filas eliminadas por el filtro de fecha, y estima una fila frente a 1,123 reales. En la consulta por rango, la estimación mejora a 1,062 y el rango de fecha forma parte de la condición del índice. Las dos consultas devolvieron la misma cantidad de filas.

Los tiempos son los de ejecuciones individuales y pueden variar por caché y carga. La comparación observada favorece el rango en esta ejecución, pero conviene repetir las pruebas antes de generalizar el resultado.

## 30. Mitigación y conclusión

La mitigación probada fue sustituir las funciones de año y mes por un rango semiabierto:

```sql
fecha_venta >= DATE '2026-01-01'
AND fecha_venta < DATE '2026-02-01'
```

La reescritura conserva las 1,123 filas observadas y permite que PostgreSQL use los límites de fecha dentro de la búsqueda del índice compuesto. Para este patrón de consulta, se recomienda el filtro por rango y mantener `idx_ventas_estado_fecha` si corresponde a consultas frecuentes. No se modificaron parámetros del servidor.

La causa probable de trabajo innecesario en la consulta inicial es aplicar `EXTRACT` sobre la columna, haciendo que la condición de fecha se evalúe como filtro en las filas leídas en vez de incorporarse como límite del índice. El hallazgo `idle in transaction` debe cerrarse aparte desde la conexión que lo abrió.

## Evidencias

### Disponibilidad y versión del servidor

![Comprobación de PostgreSQL y base bdventas](../../recursos/postgres/act4-6/26.png)

### Tamaño de la base de datos

![Tamaño de bdventas](../../recursos/postgres/act4-6/26-1.png)

### Reproducción controlada con pg_sleep

![Consulta pg_sleep de 20 segundos en ejecución](../../recursos/postgres/act4-6/27.png)

### Sesiones activas y transacción abierta

![pg_stat_activity muestra pg_sleep y una sesión idle in transaction](../../recursos/postgres/act4-6/27-2.png)

### Índices existentes

![Índices definidos para ventas](../../recursos/postgres/act4-6/28.png)

### Plan con funciones de fecha

![EXPLAIN usando EXTRACT sobre fecha_venta](../../recursos/postgres/act4-6/29.png)

### Plan con rango de fecha

![EXPLAIN usando el rango semiabierto de fechas](../../recursos/postgres/act4-6/29-1.png)
