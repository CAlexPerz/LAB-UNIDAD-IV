# Laboratorio 4.1 · Diagnóstico inicial de PostgreSQL

## Objetivo

Observar el plan de una consulta por cliente, registrar métricas disponibles de PostgreSQL y proponer hipótesis de cuello de botella con la evidencia que permitiría comprobarlas.

## Entorno observado

- Motor y herramienta: PostgreSQL en pgAdmin 4.
- Base de datos: `bdventas`.
- Tabla: `ventas`.
- Datos: la captura de carga muestra 50,000 registros generados. En el plan de consulta se observan 27 filas coincidentes y 49,976 filas descartadas; por lo tanto, se revisaron 50,003 filas en esa ejecución.
- Esquema visible: la tabla tiene una clave primaria en `id`; no se observa un índice específico para `idcliente`.

## Consultas utilizadas

```sql
EXPLAIN (ANALYZE, BUFFERS)
SELECT * FROM ventas WHERE idcliente = 101;

SELECT datname, xact_commit, xact_rollback,
       tup_inserted, tup_updated, tup_deleted
FROM pg_stat_database
WHERE datname = current_database();

SELECT pid, usename, state, wait_event_type, wait_event, query
FROM pg_stat_activity
WHERE datname = current_database();

SELECT pg_size_pretty(pg_database_size(current_database()));
```

## Resultados observados

| Métrica | Resultado de la captura | Interpretación |
|---|---:|---|
| Plan | `Seq Scan on ventas` | PostgreSQL recorrió la tabla para aplicar el filtro por `idcliente`. |
| Filas estimadas / reales | 24 / 27 | La estimación fue cercana al número real de coincidencias. |
| Filas descartadas por el filtro | 49,976 | Se leyeron muchas filas que no correspondían al cliente solicitado. |
| Buffers compartidos | 422 hits | Los bloques necesarios estaban en la caché compartida en esta ejecución; no demuestra lecturas físicas de disco. |
| Tiempo de planificación | 0.092 ms | Tiempo mostrado por el plan para planificar la consulta. |
| Tiempo de ejecución | 5.107 ms | Resultado de una ejecución; no representa por sí solo el rendimiento sostenido. |
| Tamaño de la base | 12 MB | Tamaño reportado por `pg_database_size` en la captura. |
| Contadores de `pg_stat_database` | 120 commits, 4 rollbacks, 50,068 filas insertadas, 3 actualizadas y 0 eliminadas | Son contadores acumulados del servidor/base y no necesariamente corresponden únicamente a esta práctica. |
| Sesiones | Una sesión `idle` con espera `ClientRead` y otra `active` ejecutando la consulta de actividad | La sesión activa corresponde a la consulta de diagnóstico mostrada; la captura no evidencia una espera por bloqueo. |

## Hipótesis de cuello de botella

1. **Falta de un índice útil para `idcliente` (respaldada por la evidencia del plan).** El plan muestra `Seq Scan`, descarta 49,976 filas y el esquema visible solo muestra la clave primaria `id`. Esto provoca que la consulta revise la tabla completa. Para comprobar el beneficio, se puede comparar el plan antes y después de crear un índice, usando las mismas condiciones y datos:

   ```sql
   CREATE INDEX idx_ventas_idcliente ON ventas (idcliente);
   ANALYZE ventas;

   EXPLAIN (ANALYZE, BUFFERS)
   SELECT * FROM ventas WHERE idcliente = 101;
   ```

   La hipótesis se fortalecería si el plan posterior usa un acceso por índice y disminuyen las filas/buffers leídos o el tiempo. En una tabla pequeña, un escaneo secuencial puede seguir siendo una decisión válida del optimizador.

2. **Los escaneos completos repetidos podrían elevar CPU o I/O con más carga (pendiente de comprobar).** El plan actual muestra un recorrido completo, pero 5.107 ms y 422 hits no prueban saturación de CPU ni lecturas físicas; además, la base reporta solo 12 MB. Para confirmar esta hipótesis se necesitarían varias mediciones bajo una carga controlada y métricas del sistema operativo (CPU, latencia/uso de disco), comparando también buffers y tiempos de PostgreSQL. La captura de sesiones no muestra por sí sola contención o un límite de conexiones.

## Conclusión

La consulta por `idcliente = 101` devuelve 27 filas y utiliza un escaneo secuencial que examina aproximadamente 50,003 filas. La evidencia apunta a que un índice sobre `idcliente` es una optimización que vale la pena evaluar, pero debe medirse antes y después; la ejecución capturada fue rápida y no demuestra una saturación general del servidor. No hay evidencia suficiente para afirmar un cuello de botella de CPU, disco, conexiones o bloqueos.

## Evidencias

### Definición de la tabla

![Definición de la tabla ventas](../../recursos/postgres/tabla.png)

### Carga de registros

![Carga y verificación de registros](../../recursos/postgres/registro-1000.png)

### Plan de ejecución de la consulta por cliente

![EXPLAIN ANALYZE y buffers](../../recursos/postgres/act4-1/act4-1-1.png)

### Contadores de actividad de la base de datos

![Estadísticas de pg_stat_database](../../recursos/postgres/act4-1/act4-1-2.png)

### Sesiones activas

![Sesiones en pg_stat_activity](../../recursos/postgres/act4-1/act4-1-3-1.png)

### Tamaño de la base de datos

![Tamaño reportado para bdventas](../../recursos/postgres/act4-1/act4-1-3-2.png)

## Alcance y observaciones

Este reporte documenta la evidencia disponible de PostgreSQL; no incluye resultados de MongoDB porque no se proporcionaron capturas de ese motor para esta actividad. Las consultas de esta práctica se transcribieron de las capturas de pgAdmin. Las métricas deben actualizarse si se repite la práctica con otros datos o configuración.

---

# Laboratorio 4.2 · Optimización comparativa

## Objetivo

Comparar una búsqueda por fecha con una función aplicada a la columna frente a una versión que usa un rango de fechas y solicita solo las columnas necesarias. Después se actualizan las estadísticas y se vuelve a revisar el plan.

## Entorno y datos

- Motor y herramienta: PostgreSQL en pgAdmin 4.
- Base de datos: `bdventas`; tabla: `ventas`.
- Registros observados: 50,003.
- La definición de la tabla no crea un índice sobre `fecha_venta`; por eso un `Seq Scan` puede ser esperado en estas consultas.

## Consultas comparadas

### Antes: función aplicada al filtro de fecha

```sql
EXPLAIN (ANALYZE, BUFFERS)
SELECT *
FROM ventas
WHERE EXTRACT(YEAR FROM fecha_venta) = 2025
  AND EXTRACT(MONTH FROM fecha_venta) = 1;
```

### Reescritura: rango de fechas y proyección limitada

```sql
EXPLAIN (ANALYZE, BUFFERS)
SELECT id, idcliente, fecha_venta, importe
FROM ventas
WHERE fecha_venta >= DATE '2025-01-01'
  AND fecha_venta < DATE '2025-02-01';
```

Las dos consultas filtran enero de 2025. La segunda solicita menos columnas y expresa el filtro como un intervalo semiabierto, incluyendo el 1 de enero y excluyendo el 1 de febrero.

## Resultados

| Métrica | Antes: `EXTRACT` | Después: rango y proyección, tras `ANALYZE` |
|---|---:|---:|
| Tipo de plan | `Seq Scan` | `Seq Scan` |
| Filas estimadas | 1 | 2,278 |
| Filas reales | 2,308 | 2,308 |
| Filas descartadas por el filtro | 47,695 | 47,695 |
| Buffers compartidos de la consulta | 421 hits | 421 hits |
| Tiempo de planificación | 0.139 ms | 0.095 ms |
| Tiempo de ejecución | 26.399 ms | 3.646 ms |

La estimación posterior (2,278) quedó más cerca de las 2,308 filas reales que la estimación inicial (1). Ambas consultas devolvieron la misma cantidad de filas. El plan siguió usando `Seq Scan`, coherente con la ausencia de un índice sobre `fecha_venta`.

Los tiempos corresponden a ejecuciones individuales y pueden variar por caché y carga del sistema. Como se cambió la expresión del filtro y la proyección, y además se actualizaron las estadísticas, esta comparación no permite atribuir toda la diferencia de tiempo a un solo cambio. No se creó ningún índice como parte de esta prueba.

## Actualización de estadísticas

Se ejecutó:

```sql
ANALYZE ventas;
```

La ejecución terminó correctamente. Después se volvió a ejecutar el `EXPLAIN (ANALYZE, BUFFERS)` de la consulta por rango para registrar el plan posterior.

## Evidencias

### Volumen de datos y estadísticas de la tabla

![Estadísticas y filas vivas de ventas](../../recursos/postgres/act4-2/act4-2-3.png)

### Plan inicial con filtro por función

![Plan inicial para la búsqueda de enero de 2025](../../recursos/postgres/act4-2/act4-2-5.png)

### Actualización de estadísticas

![Ejecución exitosa de ANALYZE ventas](../../recursos/postgres/act4-2/actualizar2.png)

### Plan del filtro por rango después de ANALYZE

![Plan posterior a ANALYZE para enero de 2025](../../recursos/postgres/act4-2/plan-despues-analizar.png)

## Conclusión

La consulta reescrita conserva las 2,308 filas coincidentes y la estimación de cardinalidad mejora después de `ANALYZE`. La proyección limita las columnas solicitadas. El escaneo secuencial permanece porque no hay un índice en la fecha; para esta práctica se documentó la comparación sin crear uno.

## Observación sobre otras capturas

Las capturas `act4-2-4-1.png` y `act4-2-4-2.png` muestran una búsqueda adicional para el 10 de enero de 2026, con 57 filas. Es un ejemplo válido de filtro por fecha y rango, pero no forma parte de la comparación mensual de enero de 2025 descrita arriba. La captura `act4-2-2.png` usa `estado = 'pagada'` en minúsculas, aunque la restricción de la tabla permite `Pagada`; su resultado de cero filas no se utiliza como prueba de una búsqueda exitosa.

Las consultas finales se conservaron en [querys.sql](../../sql/postgres/querys.sql). El ejemplo de estado fue corregido para usar `Pagada`, y se añadieron la consulta de conteo de registros, la consulta parametrizada y el agregado por cliente.

---

# 4.2.6 · Buenas prácticas de consulta desde aplicaciones

Esta sección aplica las recomendaciones del manual al escenario de ventas. No se proporcionó una aplicación cliente, así que las recomendaciones de pool y registro se describen como propuestas, no como configuraciones ya implementadas.

| Práctica | Aplicación al escenario de ventas |
|---|---|
| Usar consultas parametrizadas | Evitar concatenar valores recibidos por la aplicación en el SQL. Ejemplo PostgreSQL: `PREPARE ventas_cliente(integer) AS SELECT id, fecha_venta, importe FROM ventas WHERE idcliente = $1;` y luego `EXECUTE ventas_cliente(101);`. En una aplicación real, se deben usar parámetros enlazados del controlador/driver. |
| Solicitar solo las columnas necesarias | Preferir `SELECT id, idcliente, fecha_venta, importe` sobre `SELECT *` cuando la operación no necesita `estado` ni `ciudad`. |
| Usar un pool de conexiones | Configurar el pool en la aplicación con límites y tiempos de espera adecuados al entorno. No se cambió la configuración del servidor ni se probó un pool en pgAdmin. |
| Limitar resultados y paginar de forma estable | Solicitar un lote acotado y ordenar por una clave estable. Ejemplo: `SELECT id, fecha_venta, importe FROM ventas WHERE id > 1000 ORDER BY id LIMIT 100;`. |
| Evitar consultas N+1 | Si la aplicación necesita conteos y totales por cliente, agruparlos en una consulta en vez de lanzar una consulta de agregación por cada cliente: `SELECT idcliente, COUNT(*) AS num_ventas, SUM(importe) AS total_importe FROM ventas GROUP BY idcliente;`. |
| Registrar latencia y errores sin datos sensibles | Registrar nombre de operación, duración y código de error; no registrar contraseñas ni valores sensibles de parámetros. Esta práctica se recomienda para la aplicación y no se implementó en pgAdmin. |
| Probar con volúmenes representativos y revisar regresiones | La comparación se realizó con aproximadamente 50,003 registros. Conviene verificar que las consultas mantengan el resultado esperado y repetir las mediciones para reducir el efecto de variaciones de caché y carga. |

## Conclusión

Las pruebas respaldan el uso de rangos de fecha, proyecciones limitadas y estadísticas actualizadas. Las prácticas de parametrización, pool y registro deberán aplicarse en la capa de aplicación cuando exista una aplicación conectada a esta base.