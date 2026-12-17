# Laboratorio 4.7 · Automatización administrativa segura en PostgreSQL

## Alcance

Esta evidencia documenta el respaldo y la restauración de la base PostgreSQL `bdventas`. Se realizó únicamente el componente PostgreSQL; MongoDB queda fuera del alcance. El respaldo se genera con el script Bash [respaldo_bdventas.sh](./respaldo_bdventas.sh), ejecutado desde la terminal de VS Code.

El archivo `4.7 · Automatización segura.sql` contiene comandos de mantenimiento (`VACUUM`); el respaldo de la base se realiza con `pg_dump`, no con SQL ni con `VACUUM`.

## 36. Script de respaldo

El script utiliza `pg_dump` en formato custom y escribe los archivos en:

```text
/home/pacheco/Escritorio/practicas Fidel/respaldos
```

Cada ejecución agrega al registro la fecha y hora, resultado, código de salida, duración, tamaño y ruta del archivo. La conexión del script utiliza el usuario PostgreSQL `postgres`; la contraseña se solicita a la terminal y no se almacena en el archivo.

## 37. Ejecución manual

El respaldo se ejecutó manualmente desde la terminal de VS Code, alternativa permitida por la guía cuando no se programa una tarea. No se configuró `cron`.

## 38. Registro del respaldo

El registro incluye una primera ejecución fallida y la ejecución corregida:

| Fecha y hora | Resultado | Código | Duración | Tamaño | Observación |
|---|---|---:|---:|---:|---|
| 2026-12-16 21:19:14 | Fallido | 1 | 0 s | No disponible | El usuario usado no tenía permiso para leer `public.ventas`. |
| 2026-12-16 21:28:40 | Exitoso | 0 | 4 s | 636 KB | Ejecución como usuario PostgreSQL `postgres`. |

El archivo exitoso quedó en:

```text
/home/pacheco/Escritorio/practicas Fidel/respaldos/bdventas_20261216_212840.dump
```

La ejecución fallida se conservó como antecedente en el log, pero no se considera un respaldo válido. La segunda ejecución terminó con código `0` y generó un archivo de 636 KB.

## 39. Restauración de prueba

Se restauró el archivo en la base de prueba `bdventas_restore_test`, sin sobrescribir la base original `bdventas`.

Los conteos obtenidos fueron:

| Base | Filas en `ventas` |
|---|---:|
| `bdventas` (origen) | 50,003 |
| `bdventas_restore_test` (restauración) | 50,003 |

La coincidencia confirma que el respaldo se pudo restaurar y que la tabla contiene el mismo número de registros en la prueba.

## 40. Alertas propuestas

Las siguientes alertas son un diseño para la práctica; no se instalaron como notificaciones automáticas.

| Condición | Umbral y duración | Severidad | Acción |
|---|---|---|---|
| El script de respaldo termina con código distinto de `0` | Inmediata | Alta | Revisar el mensaje de error y el log; corregir permisos o conexión y repetir el respaldo. |
| No hay una entrada exitosa reciente en `registro-respaldos.log` | Más de 24 horas desde el último éxito | Alta | Comprobar si se ejecutó el script y ejecutar uno manualmente para validar. |
| Espacio libre en el volumen de respaldos | Menos de 10% libre | Advertencia | Revisar crecimiento, liberar o ampliar espacio y verificar que quede espacio para el siguiente dump. |

La captura de `df -h` registró un volumen de 468 GB, 140 GB usados, 305 GB disponibles y 32% de uso. En esa medición había espacio suficiente; el umbral propuesto de alerta es menos de 10% libre.

## Conclusión

Se generó manualmente un respaldo PostgreSQL con `pg_dump`, se registraron sus metadatos y se restauró en una base separada. El conteo de `ventas` fue 50,003 tanto en origen como en la restauración. Se definieron alertas para fallos, ausencia de respaldos recientes y poco espacio disponible, sin afirmar que se hayan automatizado.

## Evidencias

### 36. Script de respaldo

![Contenido del script Bash de respaldo](../../recursos/postgres/act4-7/36.png)

### 37. Ejecución manual exitosa

![Ejecución del script y salida exitosa](../../recursos/postgres/act4-7/37.png)

### 38. Log, código de salida, duración, tamaño y ruta

![Registro de una ejecución fallida y otra exitosa, y archivo dump creado](../../recursos/postgres/act4-7/38.png)

### 39. Restauración y verificación

![Creación de bdventas_restore_test y restauración del dump](../../recursos/postgres/act4-7/39.png)

![Conteo de ventas: origen y restauración con 50,003 filas](../../recursos/postgres/act4-7/39-1.png)

### 40. Espacio disponible para respaldos

![Uso y espacio disponible en el volumen](../../recursos/postgres/act4-7/40.png)
