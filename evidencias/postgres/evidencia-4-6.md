# Laboratorio 4.6 · Tablero y diagnóstico de PostgreSQL

## Alcance

La guía solicita métricas de PostgreSQL y MongoDB. Esta entrega documenta únicamente PostgreSQL, de acuerdo con el alcance de la práctica. Las consultas usadas para las métricas y la espera controlada están en [4.6 · Tablero y diagnóstico.sql](../../sql/postgres/4.6%20%C2%B7%20Tablero%20y%20diagn%C3%B3stico.sql). La simulación y comparación de planes del punto 34 se complementan con los scripts de diagnóstico de la actividad anterior.

## 31. Métricas recogidas

Las capturas corresponden a la base `bdventas` en PostgreSQL 19.0 sobre Ubuntu. El tamaño reportado para la base fue **24 MB**. El resultado que contiene los tamaños de tabla e índices estaba desplazado horizontalmente y sus valores no son legibles en la captura, así que no se transcriben.

Los estados de conexión observados fueron:

| Estado | Sesiones |
|---|---:|
| `active` | 1 |
| `idle` | 8 |
| `idle in transaction` | 1 |

Los contadores acumulados de `pg_stat_database` en el momento de la captura:

| Indicador | Valor | Unidad / interpretación |
|---|---:|---|
| `xact_commit` | 1,231 | transacciones confirmadas acumuladas |
| `xact_rollback` | 43 | transacciones revertidas acumuladas |
| `tup_returned` | 3,774,424 | filas recorridas/devueltas acumuladas |
| `tup_fetched` | 65,221 | filas obtenidas acumuladas |
| `tup_inserted` | 305,385 | filas insertadas acumuladas |
| `tup_updated` | 94 | filas actualizadas acumuladas |
| `tup_deleted` | 171 | filas eliminadas acumuladas |

Estos contadores son acumulados desde el reinicio o reinicio de estadísticas; no representan una tasa por segundo. Para estimar una tasa, se deben tomar dos muestras separadas por un intervalo conocido y dividir la diferencia entre los segundos transcurridos.

La salida de mantenimiento de `VACUUM (VERBOSE, ANALYZE) ventas` reportó 422 páginas de tabla procesadas, 50,003 filas vigentes estimadas y 9 filas no vigentes al momento del análisis. La operación terminó correctamente. `VACUUM` no reemplaza el tablero: es una tarea de mantenimiento cuyos resultados se registran aparte.

## 32. Tablero de indicadores

La siguiente maqueta reúne más de seis indicadores observables. Los valores corresponden a las capturas disponibles y pueden variar en una nueva consulta.

| Indicador del tablero | Valor observado | Unidad | Fuente |
|---|---:|---|---|
| Tamaño de `bdventas` | 24 | MB | `pg_database_size` |
| Sesiones activas | 1 | conexiones | `pg_stat_activity` |
| Sesiones inactivas | 8 | conexiones | `pg_stat_activity` |
| Sesiones `idle in transaction` | 1 | conexión | `pg_stat_activity` |
| Transacciones confirmadas | 1,231 | contador acumulado | `pg_stat_database.xact_commit` |
| Transacciones revertidas | 43 | contador acumulado | `pg_stat_database.xact_rollback` |
| Filas insertadas | 305,385 | contador acumulado | `pg_stat_database.tup_inserted` |
| Filas actualizadas | 94 | contador acumulado | `pg_stat_database.tup_updated` |
| Filas eliminadas | 171 | contador acumulado | `pg_stat_database.tup_deleted` |
| Filas vigentes estimadas en `ventas` | 50,003 | filas | `VACUUM/ANALYZE` |

Los tamaños específicos de la tabla y sus índices deben completarse con una captura legible del resultado de `pg_total_relation_size` y `pg_indexes_size`.

## 33. Alertas propuestas

Son umbrales de ejemplo para la maqueta; no se configuraron como alertas automáticas en PostgreSQL.

| Condición | Duración | Severidad | Acción sugerida |
|---|---:|---|---|
| Conexiones activas superan el 80% de `max_connections` | 5 minutos | Advertencia | Revisar sesiones y el pool de conexiones de la aplicación |
| Consulta permanece activa más de 30 segundos | 1 minuto | Advertencia | Revisar la consulta y ejecutar `EXPLAIN (ANALYZE, BUFFERS)` en un entorno controlado |
| Sesión `idle in transaction` dura más de 5 minutos | 5 minutos | Alta | Identificar al propietario; pedir que confirme o revierta la transacción y revisar por qué quedó abierta |

## 34. Simulación y procedimiento de diagnóstico

Se usó `SELECT pg_sleep(20);` para mantener una sesión activa durante un intervalo conocido y comprobar que podía observarse desde otra conexión. En las capturas de la actividad anterior se ve la consulta activa con espera `Timeout / PgSleep`; esto valida el monitoreo de una espera controlada, no una saturación real de CPU.

En las capturas de esta actividad también se identificó una conexión `idle in transaction` con una consulta `UPDATE ventas ... WHERE id = 1`, abierta por aproximadamente 48 minutos. Este es el hallazgo más relevante: una transacción abierta puede retener recursos y bloqueos. Debe cerrarse desde la sesión que la inició con `COMMIT` o `ROLLBACK`, según corresponda; no se recomienda terminarla desde otra sesión sin confirmar su propietario.

La comparación de planes del diagnóstico relacionado mostró que el filtro con `EXTRACT` devolvió las mismas 1,123 filas que el filtro por rango, pero la condición por rango se incorporó al acceso del índice compuesto y leyó menos bloques. Se documentó como mitigación preferir:

```sql
fecha_venta >= DATE '2026-01-01'
AND fecha_venta < DATE '2026-02-01'
```

La comparación se basa en ejecuciones individuales, por lo que los tiempos pueden variar con caché y carga.

## 35. Conclusión del reporte

PostgreSQL respondió a las consultas de diagnóstico, con una base de 24 MB y los contadores y conexiones registrados arriba. La simulación `pg_sleep` permitió comprobar cómo localizar consultas activas. Se detectó una sesión antigua `idle in transaction`, que requiere revisión y cierre desde la conexión que la abrió. Para la consulta de ventas evaluada, el rango de fechas fue una mitigación observada frente a aplicar `EXTRACT` sobre la columna.

El tablero y las alertas son una maqueta académica, no un sistema de monitoreo continuo. No se midieron CPU, memoria, I/O del sistema operativo ni tasas de operaciones por segundo con dos muestras.

## Evidencias

### Tamaño de la base y métricas de PostgreSQL

![Versión de PostgreSQL y tamaño de bdventas](../../recursos/postgres/act4-6-2/31.png)

### Conexiones agrupadas por estado

![Sesiones activas, inactivas y en transacción](../../recursos/postgres/act4-6-2/31-1.png)

### Contadores acumulados

![Contadores de actividad de pg_stat_database](../../recursos/postgres/act4-6-2/31-2.png)

### Sesión idle in transaction

![Sesión UPDATE abierta en estado idle in transaction](../../recursos/postgres/act4-6-2/31-3.png)

### Salida de VACUUM y ANALYZE

![Mantenimiento y estadísticas de la tabla ventas](../../recursos/postgres/act4-6-2/image.png)

### Espera controlada observada en la actividad 4.6.6

![pg_sleep activo junto con las sesiones observadas](../../recursos/postgres/act4-6/27-2.png)
