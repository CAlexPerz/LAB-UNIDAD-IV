# Actividad 4.6: monitoreo y diagnostico en MongoDB

## Objetivo

Consultar metricas de almacenamiento, conexiones, operaciones, indices y
estado de la coleccion; proponer un tablero y alertas basados en la linea base.

## Comandos de monitoreo

Ejecuta en `BDventas`:

```javascript
db.stats()
db.Ventas.stats()
db.serverStatus().connections
db.serverStatus().opcounters
db.serverStatus().mem
db.serverStatus().wiredTiger.cache
db.currentOp({ active: true })
db.Ventas.getIndexes()
db.Ventas.aggregate([{ $indexStats: {} }])
db.runCommand({ validate: "Ventas" })
```

Algunos datos de `serverStatus()` y `currentOp()` requieren permisos de
monitorizacion. `opcounters` son contadores acumulados: calcula operaciones por
segundo con dos muestras y el intervalo medido.

Para analizar una consulta sin modificar datos:

```javascript
db.Ventas.find({
  ciudad: "Culiacan",
  estado: "Pagada"
}).explain("executionStats")
```

En la respuesta de `validate`, registra el valor de `valid`. En `stats()`,
anota el tamano de base/coleccion y unidades. Para consultas, conserva el plan
y las cantidades examinadas y devueltas.

## Tablero y alertas

Propón al menos seis indicadores y registra la unidad, fuente e intervalo de
muestreo. Define tres alertas con umbral, duracion, severidad y accion, usando
la linea base de tu ejecucion en vez de umbrales inventados.

| Indicador | Unidad/fuente | Valor observado |
|---|---|---|
| Latencia de consulta | ms, `executionStats` | Cliente indexado: 0; fecha con escaneo: 12; fecha indexada: 0; filtro/orden pagadas: 27 |
| Documentos examinados | documentos, `executionStats` | Cliente indexado: 20; fecha antes: 50 000; fecha despues: 70; pagadas ordenadas: 35 002 |
| Operaciones | operaciones/segundo, dos muestras de `opcounters` | En 2 s: +2 comandos (1/s); inserts, queries, updates y deletes sin incremento |
| Conexiones | conexiones, `serverStatus().connections` | 16 actuales, 5 activas, 197 667 disponibles, 0 rechazadas |
| Tamano de base | bytes, `db.stats()` | `dataSize` 5 395 216; `storageSize` 2 011 136; `indexSize` 2 215 936 |
| Tamano de `Ventas` | bytes, `Ventas.stats()` | `size` 5 394 994; `storageSize` 1 953 792; indices 2 138 112 |
| Memoria/cache | MB y bytes, `serverStatus()` | residente 241 MB; cache 57 701 993 / 7 560 232 960 bytes |
| Validacion | resultado de `validate` | `valid: true`, 50 000 registros, 0 documentos invalidos, 4 indices |
| Recursos del contenedor | `docker stats --no-stream` | CPU 0.65 %; memoria 646.1 MiB / 15.08 GiB; red 359 kB recibidos / 1.05 MB enviados |
| I/O y volumen | `docker stats`, `du -sh /data/db` | I/O acumulado 420 MB leidos / 104 MB escritos; volumen `/data/db`: 213 MB |

| Alerta | Umbral y duracion | Severidad | Accion |
|---|---|---|---|
| Saturacion de conexiones | `current / (current + available) > 80 %` durante 5 min; critico si supera 95 % por 1 min | Advertencia/critica | Revisar pool, `currentOp` y conexiones que no se liberan |
| Latencia | p95 > 250 ms durante 5 min; critico si supera 500 ms por 1 min | Advertencia/critica | Capturar consulta lenta, ejecutar `explain` y revisar indices |
| Espacio en disco | Volumen del host > 80 % durante 5 min; critico > 90 % por 1 min | Advertencia/critica | Revisar crecimiento de datos/indices y ampliar o liberar espacio |

Con 16 conexiones actuales y 197 667 disponibles, la utilizacion observada fue
aproximadamente 0.008 %. `docker stats` es una fotografia del contenedor; el
I/O es acumulado y el volumen de 213 MB no indica cuanto espacio libre queda en
el disco del host. El p95 y el espacio libre deben recolectarse con metricas de
aplicacion y del sistema operativo. Los umbrales propuestos son iniciales y
deben ajustarse a una linea base sostenida.

## Diagnostico de incidente (apartado 4.6.6)

Documenta el alcance, inicio e impacto; comprueba disponibilidad y recursos;
identifica operaciones anormales; revisa cambios recientes; reproduce el plan
en un entorno controlado; y registra mitigacion, validacion y causa raiz. No
simules una carga pesada en produccion.

### Reporte de simulacion controlada

| Elemento | Resultado |
|---|---|
| Alcance | Consulta diaria sobre `BDventas.Ventas` (50 000 documentos) |
| Sintoma observado | Filtro de fecha devolvia 70 documentos tras examinar 50 000 |
| Plan inicial | `COLLSCAN`, 0 claves examinadas, 12 ms en la muestra |
| Causa | No habia indice de prefijo `fecha_venta`; el indice compuesto empezaba por `estado` |
| Mitigacion aplicada | Crear `idx_ventas_fecha` sobre `{fecha_venta: 1}` |
| Validacion | `IXSCAN`, 70 claves y 70 documentos examinados, 70 devueltos; 0 ms reportados |
| Impacto | Prueba local; no se modificaron ventas |

El tiempo de 0 ms es la resolucion entera informada por `explain`, no una
latencia fisica nula. El indice se conserva porque el filtro devuelve solo
0.14 % de los documentos; se documenta su costo adicional de almacenamiento y
escritura en la actividad 4.3.

### Capturas adjuntas del laboratorio 4.6

![Captura 01](../../recursos/mongodb/act4-6/01.png)
![Captura 02](../../recursos/mongodb/act4-6/02.png)

