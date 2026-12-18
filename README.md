# LAB-UNIDAD-IV
## Desempeño, optimización y monitoreo de bases de datos

### Alumnos

- Carlos Alexis Pérez Lizárraga
- Jesús Martín Pacheco Trujillo

# Proyecto integrador: DBA de una tienda

## Objetivo y alcance

Se evaluaron dos motores con la carga de ventas disponible: PostgreSQL y
MongoDB. Se compararon consultas, índices y agregaciones; se revisaron las
opciones de modelado, concurrencia, monitoreo y recuperación. Los resultados
de cada motor se reportan por separado: las cargas, planes y entornos no son
idénticos, así que sus tiempos no deben interpretarse como una competencia
directa entre productos.

## Entorno y datos observados

| Motor | Entorno registrado | Base, tabla/colección y volumen |
|---|---|---|
| PostgreSQL | Práctica realizada durante todo el 16-12-2026 en un equipo con Zorin OS (distribución Linux basada en Ubuntu), usando pgAdmin 4. Las evidencias reportan PostgreSQL 19.0 sobre Ubuntu; el respaldo exitoso quedó registrado a las 21:28:40. | `bdventas.ventas`. La captura inicial indica una carga de 50 000 filas; los planes y la restauración posteriores reflejan 50 003. El motivo de la diferencia de tres filas no está documentado. |
| MongoDB | MongoDB 8.0.40, imagen `mongo:8.0`, contenedor `practicaMongo` en Windows/Docker Desktop; Database Tools 100.20.1. Mediciones del 17-12-2026. | `BDventas.Ventas`: 50 000 documentos, fechas entre 2025-01-01 y 2026-11-30 UTC. |

El hardware del servidor PostgreSQL no está detallado en las evidencias. La
configuración de MongoDB publicada localmente usa `127.0.0.1:27017` y el
volumen Docker `practicaMongoData`. No se incluyen credenciales.

## Formato sugerido para registrar prácticas

La tabla integra los datos efectivamente observados. Cuando una actividad no
cuenta con una medición suficiente, se indica como pendiente o no capturada en
lugar de estimarla.

| Elemento | Registro del estudiante |
|---|---|
| Motor y versión | **PostgreSQL:** 19.0 sobre Ubuntu, pgAdmin 4. **MongoDB:** 8.0.40 en `mongo:8.0`; Database Tools 100.20.1. |
| Fecha / equipo | **PostgreSQL:** práctica durante todo el 16-12-2026 en Zorin OS (Linux basado en Ubuntu), con pgAdmin 4; respaldo exitoso a las 21:28:40. **MongoDB:** Windows con Docker Desktop; mediciones y respaldo el 17-12-2026. |
| Objetivo de la prueba | Establecer una línea base y evaluar filtros por cliente/fecha, optimización e índices; observar agregación y modelos; probar concurrencia, monitoreo y recuperación en ambos motores. |
| Comando o consulta ejecutada | **PostgreSQL:** `EXPLAIN (ANALYZE, BUFFERS)` para filtros por cliente y fecha; `ANALYZE ventas`; índices `idx_ventas_cliente` y `idx_ventas_estado_fecha`; consultas `GROUP BY`; `pg_stat_activity`; `pg_dump`/restauración. **MongoDB:** `find(...).explain("executionStats")`, rango por `fecha_venta`, `createIndex`, `aggregate`, `$inc`, `mongodump`/`mongorestore`. |
| Resultado antes | **PostgreSQL:** `Seq Scan` por cliente; 27 filas coincidentes y 49 976 descartadas (50 003 examinadas), 5.107 ms. El filtro por `EXTRACT` en enero de 2026 devolvió 1 123 filas y leyó 422 bloques de heap. **MongoDB:** sin índice de fecha, `COLLSCAN` de 50 000 documentos para devolver 70; el control por cliente examinó 50 000 para devolver 20. |
| Cambio aplicado | **PostgreSQL:** reescritura del filtro de fecha como intervalo semiabierto; actualización de estadísticas; índices por cliente y compuesto por estado/fecha. **MongoDB:** índice simple por cliente, compuesto por estado/fecha y específico por fecha; proyección limitada en el filtro diario. |
| Resultado después | **PostgreSQL:** el filtro por rango de enero de 2026 usó el índice compuesto, devolvió las mismas 1 123 filas y examinó 387 bloques de heap; tiempo mostrado de 0.150–1.250 ms. El índice por cliente produjo `Bitmap Index Scan`/`Bitmap Heap Scan` y 27 filas; no se registró un tiempo posterior comparable. **MongoDB:** el rango diario pasó a `IXSCAN`, examinó 70 claves/documentos y devolvió 70 (0 ms redondeado); la búsqueda indexada por cliente examinó 20 claves/documentos y devolvió 20. |
| Interpretación y conclusión | Los rangos de fecha permiten aprovechar mejor el índice PostgreSQL que aplicar `EXTRACT`; el índice por cliente cambió el plan a acceso por índice. La comparación mensual de 2025 también cambió proyección y estadísticas, por lo que su reducción de tiempo no se atribuye a un solo factor. En MongoDB, el índice de fecha redujo sustancialmente el trabajo del filtro selectivo. Los tiempos son muestras puntuales. El costo de escritura en PostgreSQL no está medido; el benchmark de MongoDB es pequeño y no incluye el índice de fecha añadido después. |
| Evidencia (nombre de captura/archivo) | **PostgreSQL:** [evidencia 4.1/4.2](./evidencias/postgres/evidencia.md), [4.3](./evidencias/postgres/evidencia-4-3.md), [4.4](./evidencias/postgres/evidencia-4-4.md), [4.5](./evidencias/postgres/evidencia-4-5.md), [4.6](./evidencias/postgres/evidencia-4-6.md), [diagnóstico 4.6.6](./evidencias/postgres/evidencia-4-6-6.md), [4.7](./evidencias/postgres/evidencia-4-7.md). Capturas principales: [act4-1-1.png](./recursos/postgres/act4-1/act4-1-1.png), [plan-despues-analizar.png](./recursos/postgres/act4-2/plan-despues-analizar.png), [29-1.png](./recursos/postgres/act4-6/29-1.png), [39-1.png](./recursos/postgres/act4-7/39-1.png). **MongoDB:** [diagnóstico 4.1](./evidencias/mongodb/actividad_4_1_diagnostico.md), [optimización 4.2](./evidencias/mongodb/actividad_4_2_optimizacion.md), [índices 4.3](./evidencias/mongodb/actividad_4_3_indices.md), [agregación y esquema 4.4](./evidencias/mongodb/actividad_4_4_nosql.md), [concurrencia 4.5](./evidencias/mongodb/actividad_4_5_concurrencia.md), [monitoreo 4.6](./evidencias/mongodb/actividad_4_6_monitoreo.md), [respaldo 4.7](./evidencias/mongodb/actividad_4_7_respaldo.md). |

## Resultados de PostgreSQL

### Consultas e índices

En la línea base, `EXPLAIN (ANALYZE, BUFFERS)` para `idcliente = 101` reportó
`Seq Scan`, 27 filas reales, 49 976 filas descartadas, 422 hits de buffers y
5.107 ms de ejecución. Después de crear `idx_ventas_cliente`, el plan capturado
usó `Bitmap Index Scan` y `Bitmap Heap Scan`, encontró las 27 filas y leyó 25
bloques de heap. No hay un tiempo posterior comparable documentado.

Para enero de 2025, la consulta con `EXTRACT(YEAR/MONTH FROM fecha_venta)`
devolvió 2 308 filas con estimación inicial de 1 y 26.399 ms. Después de
reescribirla como rango semiabierto, limitar las columnas y ejecutar
`ANALYZE ventas`, devolvió las mismas 2 308 filas, estimó 2 278 y registró
3.646 ms. Ambos planes conservaron `Seq Scan`: no había un índice específico
de fecha. La consulta cambió más de una cosa, así que esta medición no permite
atribuir toda la diferencia de tiempo exclusivamente al rango o a `ANALYZE`.

En el diagnóstico de enero de 2026, la consulta con funciones sobre la fecha
devolvió 1 123 ventas pagadas; el plan usó el índice compuesto solo para el
estado y leyó 422 bloques de heap. El rango semiabierto devolvió las mismas
1 123 filas, incorporó los límites de fecha al `Bitmap Index Scan` y leyó 387
bloques de heap. Los tiempos observados en el nodo superior fueron
25.940–39.881 ms con `EXTRACT` y 0.150–1.250 ms con el rango. Es una
comparación de ejecuciones puntuales; puede variar con caché y carga.

El índice compuesto también se utilizó para filtrar y ordenar ventas pagadas
de enero de 2026, devolviendo las 20 filas solicitadas mediante
`Index Scan Backward`. Para ese plan se registraron 0.586 ms de planificación
y 0.103 ms de ejecución. La agregación por cliente recorrió las 50 003 filas,
agrupó en 2 000 grupos con `HashAggregate` y usó `top-N heapsort`; el nodo
superior tardó 30.655 ms y registró 421 hits. La captura muestra el plan, pero
no los diez valores agregados, por lo que no se informan clientes ni totales
concretos.

La evidencia de PostgreSQL confirma el uso de los índices
`idx_ventas_cliente` y `idx_ventas_estado_fecha`, pero no incluye una medición
antes/después del mismo predicado para el índice compuesto. Tampoco registra
los tiempos del benchmark de escritura de 1 000 filas; ese costo queda
pendiente. Los detalles están en [4.1/4.2](./evidencias/postgres/evidencia.md),
[4.3](./evidencias/postgres/evidencia-4-3.md) y
[4.6.6](./evidencias/postgres/evidencia-4-6-6.md).

### Agregación y modelos

La comparación de modelos usó datos de demostración, porque `ventas` no
contiene nombres reales ni existe una tabla permanente `clientes`. Tanto el
modelo referenciado (con `JOIN`) como el desnormalizado devolvieron 27 ventas
para el cliente 101. Los tiempos del nodo `Sort` fueron aproximadamente
0.118–0.120 ms en la consulta referenciada y 0.074–0.075 ms en la
desnormalizada; una sola medición no demuestra una ventaja sostenida. Se
recomienda mantener el modelo normalizado como base y duplicar solo si hay una
necesidad clara de lectura o de conservar una instantánea histórica. Los
nombres `Cliente 101` usados en la prueba son ficticios.

### Concurrencia

En una sesión se actualizó la venta `id = 1` dentro de una transacción sin
confirmarla; la segunda sesión quedó esperando el bloqueo (`wait_event_type =
Lock`, `wait_event = transactionid`). También se confirmó un `COMMIT` de una
lectura `REPEATABLE READ`, pero esa consulta no demuestra por sí sola una
anomalía concurrente. La evidencia no incluye la captura de la liberación y
resolución final de la segunda sesión ni una prueba de deadlock; esos resultados
no se dan por completados. Ver [evidencia 4.5](./evidencias/postgres/evidencia-4-5.md).

### Monitoreo e incidente controlado

La base se reportó con 12 MB en la medición inicial y 24 MB en la actividad de
monitoreo; son capturas de momentos distintos. En el tablero de PostgreSQL se
observaron 1 sesión `active`, 8 `idle` y 1 `idle in transaction`. Los
contadores acumulados incluyeron 1 231 commits, 43 rollbacks, 305 385 filas
insertadas, 94 actualizadas y 171 eliminadas; no son tasas por segundo.
`VACUUM (VERBOSE, ANALYZE)` reportó 422 páginas procesadas, 50 003 filas
vigentes estimadas y 9 no vigentes.

La consulta `pg_sleep(20)` permitió localizar una espera controlada (`Timeout /
PgSleep`), no simular saturación. También se observó una sesión antigua
`idle in transaction` asociada a un `UPDATE`; las capturas dan duraciones
aproximadas distintas (24 y 48 minutos). Debe investigarse desde la conexión
propietaria antes de decidir `COMMIT` o `ROLLBACK`. No se midieron CPU, memoria
ni I/O del sistema operativo. Los umbrales de alertas documentados son
propuestas académicas, no alertas automatizadas. Ver
[tablero 4.6](./evidencias/postgres/evidencia-4-6.md) y
[diagnóstico 4.6.6](./evidencias/postgres/evidencia-4-6-6.md).

### Respaldo y restauración

El primer respaldo PostgreSQL falló con código 1 por permisos insuficientes
para leer `public.ventas`. La ejecución corregida, como usuario `postgres`,
terminó el 16-12-2026 a las 21:28:40 con código 0, duró 4 segundos y generó un
dump custom de 636 KB. Se restauró en `bdventas_restore_test`, sin sustituir el
origen: ambas bases reportaron 50 003 filas en `ventas`. No se configuró `cron`;
la ejecución fue manual. La medición del volumen de respaldo mostró 305 GB
disponibles de 468 GB. La alerta de espacio y las demás alertas son propuestas.

## Resultados de MongoDB

La búsqueda por `idcliente: 101` con `idx_ventas_idcliente` usó `IXSCAN` y
devolvió 20 documentos examinando 20 claves y 20 documentos; el escaneo
completo de control examinó 50 000 para devolver los mismos 20.

Para el rango diario de fecha, antes del índice se registró `COLLSCAN`, 50 000
documentos examinados y 70 resultados en 12 ms. Después de crear
`idx_ventas_fecha`, el plan fue `IXSCAN`, examinó 70 claves y documentos y
devolvió los mismos 70; `explain` reportó 0 ms por resolución entera, no
latencia física nula. El filtro anual de estado/fecha devolvió 18 273
registros con el índice compuesto (14 ms frente a 16 ms con escaneo); ordenar
todas las ventas pagadas devolvió 35 002 en 27 ms.

La colección conservó `_id_`, `idx_ventas_idcliente`,
`idx_ventas_estado_fecha` e `idx_ventas_fecha`, con 2 138 112 bytes de índices.
En colecciones temporales, la mediana de lotes de 5 000 inserciones fue 19 ms
con solo `_id_` y 34 ms con dos índices adicionales. La muestra es pequeña y
no incluye el índice de fecha añadido posteriormente.

La agregación de ventas pagadas devolvió los diez clientes con mayor importe;
el primero fue el cliente 81 con 164 180 y 20 operaciones. Se mantuvo
`idcliente` como referencia porque los datos no incluyen información de perfil
que justifique duplicarla. Dos sesiones concurrentes completaron 50 `$inc`
cada una y el documento de prueba quedó en `valor: 100`; el contador previo de
valor 6 no se alteró.

El monitoreo registró 16 conexiones actuales, 5 activas y 0 rechazadas; la
validación informó `valid: true`, 50 000 documentos y cero documentos
inválidos. Las alertas de conexiones, p95 y disco son propuestas; p95 y espacio
libre del host requieren telemetría continua que no proporciona una captura
puntual.

El respaldo MongoDB del 17-12-2026 generó un archivo BSON de 5 394 994 bytes;
el dump tomó 188 ms y la restauración 454 ms; ambos terminaron con código 0.
La base aislada
`BDventas_prueba_final_20261217.Ventas` quedó con 50 000 documentos y cuatro
índices. La base destino ya está ocupada: para repetir la restauración se debe
usar una base de prueba vacía distinta. Ver [evidencia MongoDB 4.7](./evidencias/mongodb/actividad_4_7_respaldo.md).

## Conclusión integrada

En PostgreSQL, la forma del predicado importa: para el mismo conjunto de
1 123 ventas de enero de 2026, el rango semiabierto permitió incorporar fecha
al acceso del índice compuesto y leer menos bloques que el filtro con
`EXTRACT`. El índice por cliente cambió el plan de escaneo completo a acceso
por índice. No se debe exagerar la conclusión: algunas comparaciones cambian
proyección y estadísticas, faltan tiempos posteriores para ciertos índices y
el costo de escritura no se midió.

En MongoDB, el índice específico de fecha produjo la reducción más clara del
trabajo de lectura (50 000 documentos a 70). El beneficio de índices debe
equilibrarse con almacenamiento y costo de escritura. En ambos motores, los
modelos deben responder a los datos disponibles y al patrón real de acceso.
Las pruebas de concurrencia y restauración quedaron aisladas para proteger la
carga original; la evidencia PostgreSQL de bloqueo aún necesita documentar el
desenlace de la segunda sesión.

Los tiempos informados son muestras de laboratorio, no SLA ni percentiles. Las
mediciones PostgreSQL y MongoDB provienen de diferentes entornos y cantidades
observadas de filas, por lo que no permiten comparar el rendimiento absoluto
entre motores.
