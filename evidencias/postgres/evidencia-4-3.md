# Laboratorio 4.3 · Diseño y evaluación de índices

## Objetivo

Evaluar índices en PostgreSQL comparando planes de ejecución para búsquedas por cliente y por estado/fecha, y reconocer el costo adicional de mantener índices durante las escrituras.

## Entorno

- Motor: PostgreSQL en pgAdmin 4.
- Base de datos: `bdventas`.
- Tabla: `ventas`.
- Volumen: 50,003 filas observadas en la práctica.
- La tabla tiene clave primaria en `id`; PostgreSQL crea automáticamente un índice para esa clave.

## Índices evaluados

Se crearon un índice simple para buscar ventas por cliente y un índice compuesto para filtrar por estado y rango de fechas:

```sql
CREATE INDEX idx_ventas_cliente
    ON ventas (idcliente);

CREATE INDEX idx_ventas_estado_fecha
    ON ventas (estado, fecha_venta);

ANALYZE ventas;
```

El índice compuesto sigue el patrón de consulta: igualdad sobre `estado` y rango sobre `fecha_venta`. PostgreSQL selecciona automáticamente el índice cuando estima que es conveniente; no se invoca por su nombre en el `SELECT`.

## Búsquedas y planes observados

### Búsqueda por cliente

Consulta evaluada:

```sql
EXPLAIN (ANALYZE, BUFFERS)
SELECT id, idcliente, fecha_venta, importe
FROM ventas
WHERE idcliente = 101;
```

El plan posterior a crear el índice mostró `Bitmap Index Scan on idx_ventas_cliente`, seguido de `Bitmap Heap Scan`. Se encontraron 27 filas; el nodo de lectura de la tabla examinó 25 bloques de heap. La medición anterior disponible en la evidencia del Laboratorio 4.1 mostraba `Seq Scan`, 27 filas coincidentes y 49,976 filas descartadas.

### Búsqueda por estado y fecha

Consulta evaluada:

```sql
EXPLAIN (ANALYZE, BUFFERS)
SELECT id, idcliente, fecha_venta, importe
FROM ventas
WHERE estado = 'Pagada'
  AND fecha_venta >= DATE '2026-01-01'
  AND fecha_venta < DATE '2026-02-01';
```

El plan mostró `Bitmap Index Scan on idx_ventas_estado_fecha` y `Bitmap Heap Scan`. Devolvió 1,123 filas, con 387 buffers compartidos en caché y 3 leídos. El tiempo de ejecución mostrado fue 1.374 ms. El valor `'Pagada'` respeta las mayúsculas de la restricción `CHECK` definida en la tabla.

No se localizó en la evidencia guardada una medición de referencia de esta misma búsqueda antes de crear el índice compuesto; por ello, el resultado confirma que el índice se usa, pero no permite una comparación antes/después completa para ese predicado.

## Medición del costo de escritura

Para evitar modificar `ventas`, el archivo SQL contiene una prueba propuesta en una copia temporal: insertar 1,000 filas con `EXPLAIN (ANALYZE, BUFFERS)` dentro de una transacción que termina con `ROLLBACK`, primero sin índices y luego con `idx_prueba_cliente` e `idx_prueba_estado_fecha`.

La captura disponible confirma que ambos índices de prueba ya existían y que se ejecutó `ANALYZE ventas_prueba_43`. No muestra el resultado ni el tiempo de la inserción antes o después de crear los índices; por tanto, el punto de comparación de escrituras queda **pendiente de completar** y no se atribuyen tiempos a esta prueba.

Para completar la comparación, en la misma sesión de pgAdmin donde existe la tabla temporal `ventas_prueba_43`, ejecuta el mismo bloque de inserción tanto antes como después de crear los índices de prueba:

```sql
BEGIN;

EXPLAIN (ANALYZE, BUFFERS)
INSERT INTO ventas_prueba_43
    (id, idcliente, fecha_venta, importe, estado, ciudad)
SELECT
    (SELECT MAX(id) FROM ventas_prueba_43) + n,
    3000 + n,
    DATE '2026-03-01' + (n % 28),
    100.00,
    CASE WHEN n % 2 = 0 THEN 'Pagada' ELSE 'Pendiente' END,
    'Culiacan'
FROM generate_series(1, 1000) AS s(n);

ROLLBACK;
```

Registra el campo `Execution Time` del plan y compáralo con el valor de la prueba sin índices. Ambas mediciones deben usar el mismo número de filas y la misma sentencia. El `ROLLBACK` evita conservar las filas de prueba. La tabla temporal pertenece a la sesión actual de pgAdmin.

## Decisión sobre el conjunto mínimo

- **Conservar `idx_ventas_cliente`** si se realizan búsquedas frecuentes por `idcliente`; el plan observado confirma que PostgreSQL lo utilizó.
- **Conservar `idx_ventas_estado_fecha`** si se repiten búsquedas que filtran por estado y rango de fecha; el plan observado también confirma su uso.
- **No crear un índice único sobre `ciudad`**: la ciudad se repite en muchas ventas y no hay una columna de correo ni una tabla `clientes` en este esquema.
- Considerar el costo de almacenamiento y de mantenimiento de ambos índices en `INSERT`, `UPDATE` y `DELETE`; completar la medición de escrituras antes de afirmar cuánto afecta en este entorno.

## Evidencia

La captura guardada muestra la creación/verificación de los índices de la tabla temporal y la actualización de estadísticas:

![Creación de índices de prueba y ANALYZE](../../recursos/postgres/act4-3/4-3.png)

Los planes de búsqueda por cliente y por estado/fecha se revisaron en pgAdmin. Para entregar evidencia visual completa, conviene guardar también esas capturas junto con la imagen anterior.

## Conclusión

Los planes observados confirman que PostgreSQL utilizó tanto el índice simple por `idcliente` como el compuesto por `(estado, fecha_venta)` para las consultas evaluadas. La decisión de conservarlos es coherente con esos patrones de búsqueda, pero la comparación del costo de escritura aún requiere ejecutar y registrar la medición posterior a la creación de los índices.
