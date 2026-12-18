// Unidad IV: cuaderno de consultas MongoDB.
// Ejecuta cada bloque manualmente en mongosh; no ejecutes el archivo completo.

use("BDventas");
const ventas = db.getCollection("Ventas");

// Preparacion y verificacion de la base de datos
db.version();
db.getCollectionNames();
ventas.countDocuments();
ventas.find().limit(5);

// Laboratorio 4.1: diagnostico inicial
 
// Plan y documentos examinados/devueltos para una consulta por cliente.
ventas.find({ idcliente: 101 }).explain("executionStats");

// Contadores acumulados; toma dos muestras y divide la diferencia entre segundos.
db.serverStatus().opcounters;

// Recursos y almacenamiento (pueden requerir permisos de monitorizacion).
db.serverStatus().mem;
db.serverStatus().wiredTiger.cache;
db.serverStatus().connections;
db.stats();
ventas.stats();

// Operaciones activas (puede requerir el privilegio inprog).
db.currentOp({ active: true });
 
// Laboratorio 4.2: consultas y comparacion antes/despues
 
// Captura esta explicacion ANTES de crear los indices de la actividad 4.3.
ventas.find({
  estado: "Pagada",
  idcliente: 101
}).explain("executionStats");

// Filtro de fecha por rango y proyeccion limitada.
ventas.find(
  {
    fecha_venta: {
      $gte: ISODate("2025-01-10T00:00:00Z"),
      $lt: ISODate("2025-01-11T00:00:00Z")
    }
  },
  { _id: 0, idcliente: 1, fecha_venta: 1, importe: 1 }
).explain("executionStats");

// MongoDB no tiene un comando ANALYZE equivalente al de PostgreSQL.
// stats() permite inspeccionar la coleccion; no fuerza una actualizacion manual
// de estadisticas del optimizador.
ventas.stats();

// Despues de guardar el plan sin indice, evalua un indice para las busquedas
// frecuentes solo por fecha. Repite el explain y compara documentos examinados.
ventas.createIndex({ fecha_venta: 1 }, { name: "idx_ventas_fecha" });
ventas.find(
  {
    fecha_venta: {
      $gte: ISODate("2025-01-10T00:00:00Z"),
      $lt: ISODate("2025-01-11T00:00:00Z")
    }
  },
  { _id: 0, idcliente: 1, fecha_venta: 1, importe: 1 }
).explain("executionStats");

// Paginacion por clave: _id en esta carga es numerico, no ObjectId.
ventas.find({ _id: { $gt: 1000 } })
  .sort({ _id: 1 })
  .limit(100);

 
// Laboratorio 4.3: diseno y evaluacion de indices
 
// Fuerza COLLSCAN para comparar sin eliminar los indices que ya existen.
ventas.find({ idcliente: 101 }).hint({ $natural: 1 }).explain("executionStats");
ventas.find({
  estado: "Pagada",
  fecha_venta: {
    $gte: ISODate("2025-01-01T00:00:00Z"),
    $lt: ISODate("2026-01-01T00:00:00Z")
  }
}).hint({ $natural: 1 }).explain("executionStats");

// Crea los indices solicitados; la misma definicion puede ejecutarse otra vez.
ventas.createIndex({ idcliente: 1 }, { name: "idx_ventas_idcliente" });
ventas.createIndex(
  { estado: 1, fecha_venta: -1 },
  { name: "idx_ventas_estado_fecha" }
);

// Repite los planes y compara IXSCAN, totalKeysExamined,
// totalDocsExamined, nReturned y executionTimeMillis.
ventas.find({ idcliente: 101 }).explain("executionStats");
ventas.find({
  estado: "Pagada",
  fecha_venta: {
    $gte: ISODate("2025-01-01T00:00:00Z"),
    $lt: ISODate("2026-01-01T00:00:00Z")
  }
}).explain("executionStats");

// Prueba controlada de escritura: ejecuta el mismo bloque antes y despues
// de crear indices. Elimina unicamente el documento de prueba reservado.
{
  const ventaPrueba = {
    _id: 900000001,
    idcliente: 1,
    fecha_venta: ISODate("2026-01-01T00:00:00Z"),
    importe: 120,
    estado: "Pagada",
    ciudad: "Culiacan"
  };
  ventas.deleteOne({ _id: ventaPrueba._id });
  const inicioInsercion = Date.now();
  ventas.insertOne(ventaPrueba);
  print("Duracion insercion (ms):", Date.now() - inicioInsercion);
  ventas.deleteOne({ _id: ventaPrueba._id });
}

 
// Laboratorio 4.4: optimizacion NoSQL, agregaciones y diseno documental
 
// Filtro/orden alineados con el indice compuesto creado en 4.3.
ventas.find({ estado: "Pagada" })
  .sort({ fecha_venta: -1 })
  .explain("executionStats");

// Diez clientes con mayor importe total en ventas pagadas.
ventas.aggregate([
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
]);

// Ejemplo opcional de indice geoespacial: coleccion y datos aislados.
// GeoJSON usa [longitud, latitud]. Ejecuta este bloque solo si haces
// la demostracion geoespacial, pues crea/actualiza la coleccion Sucursales.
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
);
db.Sucursales.createIndex({ ubicacion: "2dsphere" });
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
});

 
// Laboratorio 4.5: actualizacion atomica y concurrencia
 
// Ejecuta una sola vez antes de abrir las dos sesiones concurrentes.
db.PruebaConcurrencia.replaceOne(
  { _id: "contador-lab" },
  { _id: "contador-lab", valor: 0 },
  { upsert: true }
);

// En cada una de DOS sesiones mongosh, ejecuta varias veces:
// db.getSiblingDB("BDventas").PruebaConcurrencia.updateOne(
//   { _id: "contador-lab" }, { $inc: { valor: 1 } }
// );
// Al finalizar:
db.PruebaConcurrencia.findOne({ _id: "contador-lab" });

 
// Laboratorio 4.6: monitoreo y diagnostico
 
db.stats();
ventas.stats();
db.serverStatus().connections;
db.serverStatus().opcounters;
db.serverStatus().mem;
db.serverStatus().wiredTiger.cache;
db.currentOp({ active: true });
ventas.getIndexes();
ventas.aggregate([{ $indexStats: {} }]);
db.runCommand({ validate: "Ventas" });

// Simulacion segura: revisar un filtro selectivo sin modificar datos.
ventas.find({
  ciudad: "Culiacan",
  estado: "Pagada"
}).explain("executionStats");

