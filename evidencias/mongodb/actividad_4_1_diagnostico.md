# Actividad 4.1: diagnostico inicial en MongoDB

## Objetivo

Medir una consulta por cliente y recopilar una linea base de operaciones,
conexiones, memoria, almacenamiento y operaciones activas.

## Requisitos

- Contenedor `practicaMongo` activo y conectado a `BDventas`.
- Carga de `crea_BDventas.js` completada; se esperan 50 000 documentos en
  `Ventas`.
- Para capturar un plan inicial sin indices del laboratorio, revisa
  `getIndexes()`. Si ya creaste los indices de 4.3, registra ese hecho o
  reinicia la coleccion de practica antes de comparar; no ejecutes el cargador
  sin confirmar que puedes reemplazar sus datos.

### Compatibilidad de los datos de practica

El cargador `sql/mongodb/crea_BDventas.js` elimina y reconstruye
`BDventas.Ventas`; ejecutalo solo si deseas volver a generar los 50 000 datos.
MongoDB distingue mayusculas y minusculas, asi que usa `Ventas`, no `ventas`.
El validador exige `_id` numerico y `fecha_venta` como BSON Date. Los valores
permitidos para `estado` son `"Pagada"` y `"Pendiente"`; para `ciudad` son
`"Culiacan"`, `"Los Mochis"`, `"Guasave"`, `"Guamuchil"` y `"Mazatlan"`.
Ejemplos del material con `ObjectId`, estados en minusculas o ciudades
acentuadas no se deben insertar sin adaptarlos. Para paginar, usa el `_id`
numerico de esta carga, no un `ObjectId`.

## Comandos

Ejecuta los bloques en `mongosh`:

```javascript
use("BDventas")
db.version()
db.getCollectionNames()
db.Ventas.countDocuments()
db.Ventas.find().limit(5)
```

Consulta y guarda el plan de ejecucion de un cliente:

```javascript
db.Ventas.find({ idcliente: 101 }).explain("executionStats")
```

Recopila las metricas disponibles:

```javascript
db.serverStatus().opcounters
db.serverStatus().connections
db.serverStatus().mem
db.serverStatus().wiredTiger.cache
db.stats()
db.Ventas.stats()
db.currentOp({ active: true })
```

`serverStatus()` y `currentOp()` pueden requerir privilegios de monitorizacion.
Los contadores de `opcounters` son acumulados: toma dos muestras separadas por
un intervalo conocido y calcula la diferencia dividida entre los segundos.

## Proceso y analisis

1. Registra las versiones del servidor y el nombre exacto de la coleccion.
2. Ejecuta el `find().explain("executionStats")` por cliente.
3. Anota `executionTimeMillis`, `totalDocsExamined`, `totalKeysExamined` y
   `nReturned`. No concluyas que existe un cuello de botella a partir de una
   unica ejecucion.
4. Formula dos hipotesis y especifica que metrica o evidencia las confirmaria.
5. Compara los contadores de operaciones usando dos muestras.

## Registro

| Dato | Resultado observado |
|---|---|
| Version MongoDB | 8.0.40 |
| Documentos en `Ventas` | 50 000 |
| Fechas en los datos | 2025-01-01 a 2026-11-30 UTC |
| Plan de `idcliente: 101` con el indice disponible | `IXSCAN`, `idx_ventas_idcliente` |
| `executionTimeMillis` del plan indexado | 0 ms en la muestra |
| `totalDocsExamined` / `totalKeysExamined` | 20 / 20 |
| `nReturned` | 20 |
| Control forzando escaneo completo | 11 ms; 50 000 documentos, 0 claves y 20 resultados |
| Conexiones (muestra) | 16 actuales, 5 activas y 197 667 disponibles |
| Memoria residente / virtual | 227 MB / 3 693 MB |
| Cache WiredTiger actual / maxima configurada | 41 284 290 / 7 560 232 960 bytes |
| Base: `dataSize` / `storageSize` / `indexSize` | 5 395 153 / 2 011 136 / 1 622 016 bytes |
| Operaciones/segundo (muestra de 2 s) | 1 comando/s; 0 inserts, queries, updates y deletes/s |

El tiempo de `explain` es una medida puntual de milisegundos enteros, no un
percentil ni una garantia de latencia. En `currentOp` se observaron conexiones
de `hello`/monitorizacion y no una consulta de ventas de larga duracion.
La fotografia de tamanos y conexiones se tomo antes de agregar el indice
especifico de fecha en 4.2; por eso esta actividad refleja la linea base
inicial de tres indices en `Ventas`.

### Hipotesis y conclusion

1. **Busqueda por cliente sin indice:** confirmada por el control con
   `hint({$natural: 1})`: reviso 50 000 documentos para devolver 20. Con
   `idx_ventas_idcliente`, el plan examino 20 claves y 20 documentos.
2. **Busqueda por fecha selectiva:** confirmada en la actividad 4.2: el filtro
   diario reviso 50 000 documentos para devolver 70 porque no existe un indice
   cuyo prefijo sea `fecha_venta`. El indice compuesto actual empieza por
   `estado`, por lo que no cubre por si solo un filtro de fecha.

Los contadores de throughput y recursos son una sola fotografia local; no
representan una carga sostenida ni deben extrapolarse a produccion.

### Capturas adjuntas

![Resumen de carga y distribucion](../../recursos/mongodb/act4-1/tabla.png)
![Verificacion de 50 000 documentos](../../recursos/mongodb/act4-1/verificacion-50000-registros.png)
![Captura 01](../../recursos/mongodb/act4-1/01.png)
![Captura 02](../../recursos/mongodb/act4-1/02.png)
![Captura 03](../../recursos/mongodb/act4-1/03.png)
![Captura 04](../../recursos/mongodb/act4-1/04.png)
![Captura 05](../../recursos/mongodb/act4-1/05.png)
![Captura 06](../../recursos/mongodb/act4-1/06.png)
![Captura 07](../../recursos/mongodb/act4-1/07.png)

