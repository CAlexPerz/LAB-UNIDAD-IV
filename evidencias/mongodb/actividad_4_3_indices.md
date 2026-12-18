# Actividad 4.3: diseno y evaluacion de indices

## Objetivo

Comparar los planes de busqueda por cliente y por estado/fecha antes y despues
de crear un indice simple y uno compuesto. Observar tambien el costo de
escritura.

## Requisitos

- Base de practica con `BDventas.Ventas`.
- Anota los indices que ya existen con `getIndexes()`. Si vuelves a ejecutar
  esta practica, las definiciones creadas anteriormente permanecen.

## 1. Planes antes de crear los indices

Los indices de esta actividad ya existian en la instancia. Para reproducir el
control sin indice sin borrarlos, se forzo un escaneo natural:

```javascript
db.Ventas.getIndexes()
db.Ventas.find({ idcliente: 101 }).hint({ $natural: 1 }).explain("executionStats")
db.Ventas.find({
  estado: "Pagada",
  fecha_venta: {
    $gte: ISODate("2025-01-01T00:00:00Z"),
    $lt: ISODate("2026-01-01T00:00:00Z")
  }
}).hint({ $natural: 1 }).explain("executionStats")
```

## 2. Crear los indices solicitados

```javascript
db.Ventas.createIndex(
  { idcliente: 1 },
  { name: "idx_ventas_idcliente" }
)
db.Ventas.createIndex(
  { estado: 1, fecha_venta: -1 },
  { name: "idx_ventas_estado_fecha" }
)
```

Repite las consultas sin el hint para que el optimizador pueda elegir indices:

```javascript
db.Ventas.find({ idcliente: 101 }).explain("executionStats")
db.Ventas.find({
  estado: "Pagada",
  fecha_venta: {
    $gte: ISODate("2025-01-01T00:00:00Z"),
    $lt: ISODate("2026-01-01T00:00:00Z")
  }
}).explain("executionStats")
```

Compara `IXSCAN`,
`totalKeysExamined`, `totalDocsExamined`, `nReturned` y
`executionTimeMillis`. Un escaneo completo no es necesariamente ineficiente:
considera la selectividad y la proporcion de documentos devueltos.

## 3. Comparar escrituras

Ejecuta este bloque una vez antes de crear los indices y una vez despues. Usa
solo la base desechable de laboratorio. El `_id` reservado se limpia antes y
despues de cada insercion:

```javascript
{
  const ventaPrueba = {
    _id: 900000001,
    idcliente: 1,
    fecha_venta: ISODate("2026-01-01T00:00:00Z"),
    importe: 120,
    estado: "Pagada",
    ciudad: "Culiacan"
  };
  db.Ventas.deleteOne({ _id: ventaPrueba._id });
  const inicio = Date.now();
  db.Ventas.insertOne(ventaPrueba);
  print("Duracion insercion (ms):", Date.now() - inicio);
  db.Ventas.deleteOne({ _id: ventaPrueba._id });
}
```

Una insercion es una muestra pequena y puede variar por cache y carga. Registra
varias repeticiones si el entorno lo permite; no presentes una medicion aislada
como una conclusion universal.

## Registro y decision

| Caso | Indice/etapa | Tiempo (ms) | Docs examinados | Claves examinadas | Resultado |
|---|---|---:|---:|---:|---|
| Cliente, control `COLLSCAN` | `hint({$natural: 1})` | 11 | 50 000 | 0 | 20 devueltos |
| Cliente, plan indexado | `idx_ventas_idcliente` | 0 | 20 | 20 | 20 devueltos |
| Estado/fecha, control `COLLSCAN` | `hint({$natural: 1})` | 16 | 50 000 | 0 | 18 273 devueltos |
| Estado/fecha, plan indexado | `idx_ventas_estado_fecha` | 14 | 18 273 | 18 273 | 18 273 devueltos |

El control con `hint({$natural: 1})` fuerza un escaneo para comparar el trabajo
actual; es una aproximacion controlada, no una captura historica tomada antes
de crear los indices. Los tiempos dependen de cache y carga. En estado/fecha,
el filtro devuelve alrededor del 36.5 % de la coleccion, por lo que la mejora
de tiempo en esta muestra es modesta.

### Costo de escritura medido

Para no modificar `Ventas`, se compararon inserciones por lotes de 5 000
documentos en dos colecciones temporales equivalentes: una con solo el indice
`_id_` y otra con los dos indices del ejercicio. Se hicieron tres lotes por
coleccion y luego se eliminaron unicamente esas dos colecciones temporales.

| Lote | Sin indices adicionales (ms) | Con dos indices adicionales (ms) |
|---|---:|---:|
| 1 | 44 | 36 |
| 2 | 19 | 34 |
| 3 | 19 | 34 |
| Mediana | 19 | 34 |

La mediana de esta prueba fue 15 ms mayor con los indices (aprox. 79 % sobre
19 ms). El primer lote muestra calentamiento/carga variable; son solo 3
repeticiones locales y no una garantia de rendimiento general. El tercer indice
de fecha sola se agrego despues de este benchmark; por tanto, el benchmark
cuantifica dos indices adicionales, no los tres indices de trabajo finales.

Los indices de `Ventas` son `_id_`, `idx_ventas_idcliente`,
`idx_ventas_estado_fecha` y `idx_ventas_fecha`. Sus tamanos observados fueron
614 400, 327 680, 618 496 y 577 536 bytes, respectivamente; el total fue
2 138 112 bytes. El conjunto de trabajo minimo conserva el indice por cliente,
el compuesto para estado/fecha y el de fecha sola, justificado por el rango
diario de 70 resultados que antes examinaba 50 000 documentos. No se creo el
indice unico `Clientes.correo`, porque la coleccion y el campo no forman parte
de esta carga.

Cada indice acelera patrones concretos, pero aumenta almacenamiento y trabajo
de escritura; elimina un indice solo despues de comprobar que no se usa.

### Capturas adjuntas

![Captura 01](../../recursos/mongodb/act4-3/01.png)
![Captura 02](../../recursos/mongodb/act4-3/02.png)
![Captura 03](../../recursos/mongodb/act4-3/03.png)
![Captura 04](../../recursos/mongodb/act4-3/04.png)
![Captura 05](../../recursos/mongodb/act4-3/05.png)
![Captura 06](../../recursos/mongodb/act4-3/06.png)
![Captura 07](../../recursos/mongodb/act4-3/07.png)
![Captura 08](../../recursos/mongodb/act4-3/08.png)
![Captura 09](../../recursos/mongodb/act4-3/09.png)

