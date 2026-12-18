# Actividad 4.2: optimizacion comparativa

## Objetivo

Analizar una busqueda sin indice especifico, usar un rango de fechas y limitar
la proyeccion, y comparar las estadisticas de ejecucion.

## Requisitos

- `BDventas.Ventas` cargada con 50 000 documentos.
- Ejecutar la consulta de linea base antes de crear indices de la actividad
  4.3. Si esos indices existen, anotalo: cambiarian el plan.

## Comandos

Consulta de busqueda por estado y cliente:

```javascript
db.Ventas.find({
  estado: "Pagada",
  idcliente: 101
}).explain("executionStats")
```

Filtro de fecha mediante un rango semiabierto y proyeccion limitada:

```javascript
db.Ventas.find(
  {
    fecha_venta: {
      $gte: ISODate("2025-01-10T00:00:00Z"),
      $lt: ISODate("2025-01-11T00:00:00Z")
    }
  },
  { _id: 0, idcliente: 1, fecha_venta: 1, importe: 1 }
).explain("executionStats")
```

Inspeccion de la coleccion y paginacion por clave:

```javascript
db.Ventas.stats()
db.Ventas.find({ _id: { $gt: 1000 } })
  .sort({ _id: 1 })
  .limit(100)
```

En esta carga `_id` es numerico; no uses el filtro `ObjectId` del ejemplo
general de la guia. MongoDB no tiene un comando `ANALYZE` equivalente al de
PostgreSQL: `stats()` inspecciona la coleccion, pero no fuerza una actualizacion
manual de estadisticas del optimizador.

Despues de guardar el plan original, crea el indice especifico y repite el
mismo filtro:

```javascript
db.Ventas.createIndex(
  { fecha_venta: 1 },
  { name: "idx_ventas_fecha" }
)
db.Ventas.find(
  {
    fecha_venta: {
      $gte: ISODate("2025-01-10T00:00:00Z"),
      $lt: ISODate("2025-01-11T00:00:00Z")
    }
  },
  { _id: 0, idcliente: 1, fecha_venta: 1, importe: 1 }
).explain("executionStats")
```

La creacion es idempotente para la misma definicion. Si ya existe el indice,
`createIndex` devuelve su nombre.

## Proceso y comparacion

1. Guarda el plan de la busqueda inicial por estado/cliente.
2. Guarda el plan del rango de fecha y la proyeccion.
3. Mide el rango otra vez despues de crear `idx_ventas_fecha`.
4. Compara tiempo, documentos/claves examinados, documentos devueltos y campos
   transferidos. Un
   `COLLSCAN` puede ser razonable si no hay indice adecuado o el filtro devuelve
   gran parte de la coleccion.
5. El resultado fue 70 filas antes y despues; el cambio redujo los documentos
   examinados de 50 000 a 70 y el plan cambio de `COLLSCAN` a `IXSCAN`.

| Consulta | Tiempo (ms) | Docs examinados | Claves examinadas | Devueltos |
|---|---:|---:|---:|---:|
| Estado/cliente | 0 | 20 | 20 | 20 |
| Rango de fecha/proyeccion antes del indice | 12 | 50 000 | 0 | 70 |
| Rango de fecha/proyeccion despues del indice | 0 | 70 | 70 | 70 |

La busqueda por estado/cliente uso `idx_ventas_idcliente` y filtro el estado
despues de recuperar sus 20 documentos. Para el rango diario, la proyeccion
limito los campos devueltos, pero antes del cambio el plan fue `COLLSCAN`:
examino toda la coleccion para devolver 70 documentos. El indice compuesto
`{estado: 1, fecha_venta: -1}` no ayuda a una consulta que filtra solo
`fecha_venta`, porque no se proporciona la clave inicial `estado`.

Se agrego `idx_ventas_fecha` para el patron frecuente de rango de fecha. Despues
del cambio el plan usa `IXSCAN`, examina 70 claves y 70 documentos, y devuelve
los mismos 70. `executionTimeMillis` paso de 12 a 0 ms en estas muestras
puntuales; el cero es la precision entera del explain, no tiempo fisico nulo.
El indice ocupa 577 536 bytes. Se justifica si las busquedas por fecha son
recurrentes; agrega costo de almacenamiento y escritura.

### Capturas adjuntas

![Captura 01](../../recursos/mongodb/act4-2/01.png)
![Captura 02](../../recursos/mongodb/act4-2/02.png)
![Captura 03](../../recursos/mongodb/act4-2/03.png)

