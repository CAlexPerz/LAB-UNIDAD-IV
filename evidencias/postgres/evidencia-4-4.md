# Laboratorio 4.4 · Consultas, agregacion y modelos de datos en PostgreSQL

## Alcance

La guia presenta este laboratorio con ejemplos de postgresqls. Como esta practica se realizara unicamente en PostgreSQL, se adaptan sus objetivos a consultas relacionales. La tabla disponible es `ventas` y contiene `idcliente`, pero no existe una tabla `clientes` ni nombres reales de clientes.

Las consultas y tablas temporales de demostracion estan en [querys.sql](../../sql/postgres/querys.sql), bajo el encabezado del Laboratorio 4.4. Las tablas `*_demo_44` son temporales y no modifican las tablas permanentes.

## 16. Indice compuesto y consulta filtrada/ordenada

Se reutiliza el indice compuesto creado en el Laboratorio 4.3:

```sql
CREATE INDEX IF NOT EXISTS idx_ventas_estado_fecha
    ON ventas (estado, fecha_venta);
```

Consulta evaluada:

```sql
EXPLAIN (ANALYZE, BUFFERS)
SELECT id, idcliente, fecha_venta, importe
FROM ventas
WHERE estado = 'Pagada'
  AND fecha_venta >= DATE '2026-01-01'
  AND fecha_venta < DATE '2026-02-01'
ORDER BY fecha_venta DESC
LIMIT 20;
```

El indice organiza primero por `estado` y despues por `fecha_venta`; como el filtro fija el estado, PostgreSQL puede recorrer el rango de fechas en sentido descendente para el orden solicitado. La captura de pgAdmin confirma que el optimizador eligio `Index Scan Backward using idx_ventas_estado_fecha`. El plan devolvio las 20 filas solicitadas; el nodo de limite registro aproximadamente 0.029–0.070 ms. Se observaron 20 buffers compartidos en la lectura del indice, 0.586 ms de planificacion y 0.103 ms de ejecucion.

## 17. Ventas agrupadas por cliente

En PostgreSQL, la agregacion equivalente a un pipeline de ventas agrupadas se expresa con `GROUP BY`:

```sql
EXPLAIN (ANALYZE, BUFFERS)
SELECT idcliente,
       COUNT(*) AS cantidad_ventas,
       SUM(importe) AS total_importe
FROM ventas
GROUP BY idcliente
ORDER BY total_importe DESC
LIMIT 10;
```

La consulta devolvio diez clientes. El plan recorrio las 50,003 ventas con `Seq Scan`, agrupo por `idcliente` con `HashAggregate` (2,000 grupos) y aplico un `top-N heapsort` para ordenar por importe. El nodo `Limit` completo tardo aproximadamente 30.655 ms; el escaneo registro 421 buffers compartidos en caché. El escaneo secuencial es razonable porque la agregacion necesita considerar las ventas para calcular los totales de todos los clientes.

## 18. Modelo referenciado y modelo desnormalizado

Para comparar las alternativas sin cambiar el esquema permanente, el SQL crea tablas temporales de demostracion:

- **Referenciado/normalizado:** `clientes_demo_44` mantiene una fila por `idcliente`; `ventas_referenciadas_demo_44` conserva el identificador del cliente. Consultar el nombre junto con la venta requiere un `JOIN`. En un esquema permanente, `ventas.idcliente` se declararia como clave foranea a `clientes.idcliente`.
- **Desnormalizado:** `ventas_desnormalizadas_demo_44` repite un nombre de cliente en cada venta y puede consultarse sin hacer el `JOIN`.

Como el conjunto de datos no contiene nombres reales ni tabla de clientes, la demostracion genera etiquetas como `Cliente 101`. Esos nombres son datos ficticios para comparar las formas de consulta, no datos del negocio.

Consultas comparadas:

```sql
EXPLAIN (ANALYZE, BUFFERS)
SELECT c.nombre_cliente, v.fecha_venta, v.importe
FROM ventas_referenciadas_demo_44 AS v
JOIN clientes_demo_44 AS c USING (idcliente)
WHERE v.idcliente = 101
ORDER BY v.fecha_venta DESC;
```

```sql
EXPLAIN (ANALYZE, BUFFERS)
SELECT nombre_cliente, fecha_venta, importe
FROM ventas_desnormalizadas_demo_44
WHERE idcliente = 101
ORDER BY fecha_venta DESC;
```

| Aspecto | Referenciado | Desnormalizado |
|---|---|---|
| Lectura de venta con nombre | Requiere `JOIN` | Consulta directa |
| Actualizar el nombre actual | Se actualiza una fila de cliente | Puede requerir actualizar muchas ventas |
| Consistencia | Una fuente central del nombre; se puede reforzar con clave foranea | Puede haber copias desactualizadas |
| Almacenamiento | Menor duplicacion | Repite el nombre en cada venta |
| Uso adecuado | Modelo general cuando se necesita integridad y mantenimiento sencillo | Lecturas muy frecuentes o captura intencional de un dato historico |

Una venta puede requerir conservar el nombre que tenia el cliente al momento de la compra. Si ese es el requisito, guardar un nombre como fotografia historica puede ser intencional; no debe confundirse con mantener sincronizada una copia del nombre actual.

La captura del modelo referenciado muestra 27 ventas para `idcliente = 101`. El plan usa `Bitmap Heap Scan` para las ventas y un `Nested Loop` con busqueda por la clave primaria de `clientes_demo_44`, seguido de ordenamiento por fecha. En `act18.png`, el nodo `Sort` registro aproximadamente 0.118–0.120 ms.

La captura `act18-1.png` muestra el modelo desnormalizado tambien devolviendo 27 ventas. El plan usa `Bitmap Heap Scan` y `Bitmap Index Scan` sobre `idx_ventas_desnorm_demo_cliente`, y no necesita `JOIN`; el nodo `Sort` registro aproximadamente 0.074–0.075 ms. Son mediciones puntuales de pgAdmin, no una prueba repetida suficiente para asegurar que la diferencia se mantenga con otras cargas.

## 19. Decision y estado de la evidencia

Para este esquema se recomienda mantener el modelo referenciado como diseño base: `idcliente` identifica al cliente y los datos del cliente deberian almacenarse en una tabla propia si se incorporan a la practica. El modelo desnormalizado conviene solo si se justifica por lecturas frecuentes o por una necesidad explicita de conservar informacion historica.

Los puntos 16, 17 y 18 cuentan con planes observables. La comparacion del punto 18 muestra que ambas versiones devuelven 27 filas; la referenciada realiza un `JOIN`, mientras que la desnormalizada consulta directamente la tabla de ventas. Las capturas de 16 y 17 muestran los planes, no las filas de resultado. Para conservar tambien los diez valores agregados, ejecuta la consulta del punto 17 sin `EXPLAIN` y guarda la salida tabular:

```sql
SELECT idcliente,
       COUNT(*) AS cantidad_ventas,
       SUM(importe) AS total_importe
FROM ventas
GROUP BY idcliente
ORDER BY total_importe DESC
LIMIT 10;
```

La imagen `19-1.png` muestra una consulta a `pg_stat_activity` que busca esperas de tipo `Lock` y devuelve cero filas; corresponde a la actividad de bloqueos, no a este laboratorio.

## Evidencias

### Punto 16: indice compuesto y filtro/orden

![Plan de la consulta ordenada con el indice compuesto](../../recursos/postgres/act4-4/16.png)

### Punto 17: agregacion por cliente

![Plan de agregacion de ventas por cliente](../../recursos/postgres/act4-4/17.png)

### Punto 18: planes comparados

![Plan de consulta con JOIN para el modelo referenciado](../../recursos/postgres/act4-4/act18.png)

![Plan de consulta directa para el modelo desnormalizado](../../recursos/postgres/act4-4/act18-1.png)

La captura existente `mantenimiento.png` muestra `REINDEX`
