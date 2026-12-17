# Laboratorio 4.5 · Transacciones y concurrencia en PostgreSQL

## Alcance de esta evidencia

Este documento registra la actividad realizada hasta el punto **4.5.2, Bloqueos**, usando PostgreSQL y pgAdmin 4 sobre la base `bdventas`. Se documentan las pruebas de aislamiento y la espera de una segunda sesión al intentar modificar una fila retenida por la primera. Los puntos posteriores, incluido el deadlock, no forman parte de esta evidencia todavía.

## 20. Transacción y modificación sin confirmar

Se comprobó primero que las filas `id = 1` e `id = 2` existían en `ventas`; la consulta devolvió ambas filas.

En la sesión A se inició una transacción y se modificó la venta `id = 1` sin confirmar inmediatamente:

```sql
BEGIN;
UPDATE ventas
SET importe = importe + 1
WHERE id = 1;
```

La transacción abierta conserva el bloqueo de la fila modificada hasta que se ejecuta `COMMIT` o `ROLLBACK`.

## 21. Segunda sesión y observación del bloqueo

Mientras la transacción A seguía abierta, la sesión B intentó actualizar la misma fila:

```sql
BEGIN;
UPDATE ventas
SET importe = importe + 1
WHERE id = 1;
```

La consulta de B quedó esperando. Desde otra conexión se consultó la actividad:

```sql
SELECT pid, wait_event_type, wait_event, state, query
FROM pg_stat_activity
WHERE datname = current_database()
  AND wait_event_type = 'Lock';
```

La captura `secion3.png` muestra una sesión con `wait_event_type = Lock`, `wait_event = transactionid`, `state = active` y la sentencia `UPDATE ventas SET importe = importe + 1 WHERE id = 1;`. Esto confirma que la segunda sesión estaba esperando a que terminara la transacción que mantenía el bloqueo.

## 22. Liberación y resultado

La espera se resuelve cuando la sesión A finaliza su transacción:

```sql
ROLLBACK;
```

o, si se desea conservar el cambio:

```sql
COMMIT;
```

En esta práctica se recomienda `ROLLBACK` para no cambiar permanentemente el importe de prueba. Cuando A termina, B puede continuar; después debe terminarse también la transacción B con `ROLLBACK` para descartar su modificación de prueba.

Las capturas disponibles prueban directamente la espera de B, pero no muestran el resultado posterior a liberar el bloqueo. Por eso queda pendiente guardar una captura de la resolución de B y confirmar que ambas transacciones finalizaron. Los scripts de apoyo están en [4.5Concurrencia controlada-A.sql](../../sql/postgres/4.5Concurrencia%20controlada-A.sql) y [4.5Concurrencia controlada-B.sql](../../sql/postgres/4.5Concurrencia%20controlada-B.sql).

## Aislamiento `REPEATABLE READ`

También se ejecutó correctamente una transacción de lectura con aislamiento `REPEATABLE READ`:

```sql
BEGIN;
SET TRANSACTION ISOLATION LEVEL REPEATABLE READ;
SELECT * FROM ventas WHERE idcliente = 101;
COMMIT;
```

pgAdmin mostró `COMMIT` exitoso. Esta consulta confirma el uso del nivel de aislamiento, pero por sí sola no produce una espera de bloqueo: la lectura MVCC no bloquea la fila como lo hace una actualización concurrente.

## Interpretación

PostgreSQL mantiene bloqueos de fila para coordinar escrituras concurrentes. Si una transacción modifica una fila y no confirma ni revierte, otra transacción que intente modificar esa misma fila debe esperar. Al finalizar la primera transacción, PostgreSQL permite que la segunda continúe o falle según el estado y las reglas de concurrencia aplicables.

## Evidencias

### Verificación de las filas usadas en la prueba

![Comprobación de las filas 1 y 2 en ventas](../../recursos/postgres/act4-5/21.png)

### Ejecución de la transacción de lectura

![Transacción con nivel REPEATABLE READ](../../recursos/postgres/act4-5/act4-5-1.png)

### Sesión B esperando por el bloqueo

![Actualización en espera en la segunda sesión](../../recursos/postgres/act4-5/22.png)

### Consulta de monitoreo de sesiones bloqueadas

![pg_stat_activity muestra una sesión esperando por transactionid](../../recursos/postgres/act4-5/secion3.png)
