# Actividad 4.4: optimizacion NoSQL, agregaciones y esquema documental

## Objetivo

Probar un indice compuesto con filtro y orden, ejecutar una agregacion de ventas
por cliente, y comparar conceptualmente un esquema referenciado con uno
desnormalizado.

## Requisitos

- `BDventas.Ventas` cargada.
- Para el filtro/orden, crea o conserva el indice
  `{ estado: 1, fecha_venta: -1 }` de la actividad 4.3.

## 1. Filtro y orden con indice compuesto

```javascript
db.Ventas.find({ estado: "Pagada" })
  .sort({ fecha_venta: -1 })
  .explain("executionStats")
```

Revisa el plan, `totalKeysExamined`, `totalDocsExamined`, `nReturned` y
`executionTimeMillis`. El indice puede no ayudar si la consulta devuelve una
parte muy grande de la coleccion.

Resultado medido: se uso `idx_ventas_estado_fecha`, con 35 002 claves y
documentos examinados, 35 002 resultados y 27 ms. La consulta devuelve el
70.0 % de `Ventas`; aunque el indice proporciona el orden solicitado, leer esa
porcion amplia sigue teniendo costo.

## 2. Agregacion por cliente

```javascript
db.Ventas.aggregate([
  { $match: { estado: "Pagada" } },
  {
    $group: {
      _id: "$idcliente",
      totalVentas: { $sum: "$importe" },
      operaciones: { $sum: 1 }
    }
  },
  { $sort: { totalVentas: -1 } },
  { $limit: 10 }
])
```

El `$match` temprano reduce los documentos que pasan al agrupamiento. Esta
ejecucion produjo los siguientes diez clientes:

| Cliente (`_id`) | Importe total | Operaciones |
|---:|---:|---:|
| 81 | 164 180 | 20 |
| 2491 | 163 360 | 20 |
| 2051 | 162 960 | 20 |
| 341 | 162 940 | 20 |
| 2401 | 162 540 | 20 |
| 1961 | 162 140 | 20 |
| 251 | 162 120 | 20 |
| 2311 | 161 720 | 20 |
| 601 | 161 700 | 20 |
| 1871 | 161 320 | 20 |

## 3. Comparacion de diseno documental

El esquema cargado guarda `idcliente` en cada venta y funciona como referencia.
Los siguientes documentos son ejemplos conceptuales; el nombre del cliente no
esta en la carga y los ejemplos no deben insertarse en `Ventas` sin adaptarlos
a su validador.

**Referenciado:** una venta guarda `idcliente: 101`; los datos del cliente se
mantienen en una coleccion separada `Clientes`, con `_id: 101`.

**Desnormalizado:** la venta puede incluir una instantanea, por ejemplo
`cliente: { id: 101, nombre: "<nombre de prueba>" }`.

Para esta practica se recomienda conservar `idcliente` como referencia: no hay
datos de perfil del cliente en la carga y no se necesita duplicar informacion
que no existe. Si la aplicacion leyera siempre el perfil junto con la venta,
una instantanea embebida podria ahorrar una lectura adicional, a cambio de
duplicacion y posible desactualizacion. Para datos historicos de venta, la
instantanea del nombre/direccion usada al momento de comprar puede ser util,
pero requiere definir que campos quedan congelados.

## Ejemplo geoespacial opcional

Solo si se solicita esa demostracion, crea el indice sobre GeoJSON en una
coleccion independiente:

```javascript
db.Sucursales.replaceOne(
  { _id: "sucursal-centro" },
  {
    _id: "sucursal-centro",
    nombre: "Centro",
    ubicacion: {
      type: "Point",
      coordinates: [-107.394, 24.799]
    }
  },
  { upsert: true }
)
db.Sucursales.createIndex({ ubicacion: "2dsphere" })
db.Sucursales.find({
  ubicacion: {
    $near: {
      $geometry: {
        type: "Point",
        coordinates: [-107.394, 24.799]
      },
      $maxDistance: 5000
    }
  }
})
```

Las coordenadas se expresan como `[longitud, latitud]`; la distancia esta en
metros. Este ejemplo no modifica `Ventas`.

### Capturas adjuntas

![Captura 01](../../recursos/mongodb/act4-4/01.png)
![Captura 02](../../recursos/mongodb/act4-4/02.png)
![Captura 03](../../recursos/mongodb/act4-4/03.png)
![Captura 04](../../recursos/mongodb/act4-4/04.png)
![Captura 05](../../recursos/mongodb/act4-4/05.png)

