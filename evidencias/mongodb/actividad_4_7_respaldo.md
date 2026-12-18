# Actividad 4.7: respaldo y restauracion MongoDB

## Objetivo

Crear un respaldo de `BDventas.Ventas`, restaurarlo en una base de prueba y
verificar el conteo sin sobrescribir la base original.

## Requisitos

- Contenedor `practicaMongo` activo.
- Usuario autorizado para respaldo/restauracion.
- `mongodump` y `mongorestore` disponibles en el contenedor. Si no existen,
  instala MongoDB Database Tools compatibles y ejecuta las utilerias desde el
  host contra el puerto publicado.

## Crear y copiar el respaldo

Ejecuta desde PowerShell:

```powershell
docker exec -it practicaMongo mongodump --username "adminLab" --authenticationDatabase admin --db BDventas --collection Ventas --out /tmp/backup_tienda_final_20261217
```

Proporciona la contrasena en el prompt. Copia el directorio al host y sustituye
la ruta de destino por una carpeta real de evidencias:

```powershell
docker cp practicaMongo:/tmp/backup_tienda_final_20261217 "D:\Almacenamiento EXT\Archivos Personales\Uni\Sem 7\DBA\Laboratorio\LAB-UNIDAD-IV\evidencias\mongodb\backup_tienda_final_20261217"
```

Registra fecha, duracion, codigo de salida, tamano y ubicacion. No incluyas
credenciales en el informe.

## Restaurar en la base de prueba

El destino debe estar vacio para evitar conflictos. La forma explicita de
restaurar un archivo BSON individual fija la base y la coleccion destino:

```powershell
docker exec -it practicaMongo mongorestore --username "adminLab" --authenticationDatabase admin --db BDventas_prueba_final_20261217 --collection Ventas /tmp/backup_tienda_final_20261217/BDventas/Ventas.bson
```

No uses `--drop` sin confirmar que la coleccion destino es desechable. Esta
restauracion no debe escribir en `BDventas.Ventas`.

Verifica el total restaurado:

```powershell
docker exec -it practicaMongo mongosh --username "adminLab" --authenticationDatabase admin --quiet --eval "db.getSiblingDB('BDventas_prueba_final_20261217').Ventas.countDocuments()"
```

El conteo verificado fue `50000`; la restauracion informo 50 000 documentos y
cero fallos. El namespace destino fue
`BDventas_prueba_final_20261217.Ventas`, por lo que la fuente no se
sobrescribio. El directorio BSON y su metadata permanecen en el contenedor;
tambien se copio al host, fuera del ciclo de vida del contenedor. La
restauracion de prueba verifico los cuatro indices guardados en metadata.

Estas son las rutas de la ejecucion registrada y ya existen. No repitas el
`mongodump` en la misma carpeta ni restaures otra vez en
`BDventas_prueba_final_20261217.Ventas` sin preparar un destino vacio: usa un
nuevo sufijo para el respaldo y una base de prueba nueva para una repeticion.

> Una ejecucion anterior con `--nsFrom`/`--nsTo` sobre la ruta directa al `.bson`
> reporto duplicados de `_id` en `BDventas.Ventas` y dejo el conteo de
> `BDventas_prueba.Ventas` en cero. Ese resultado no es una restauracion valida;
> usa la forma explicita `--db <base_prueba_vacia> --collection Ventas` y vuelve
> a verificar.

## Registro

| Dato | Resultado |
|---|---|
| Fecha/hora | 2026-12-17 22:59:32 (hora local UTC-07) |
| Version de Database Tools | 100.20.1 |
| Duracion observada del dump | 188 ms desde PowerShell, incluyendo `docker exec` |
| Codigo de salida del dump | 0 |
| Duracion observada del restore | 454 ms desde PowerShell, incluyendo `docker exec` |
| Codigo de salida del restore | 0 |
| Archivo BSON | `/tmp/backup_tienda_final_20261217/BDventas/Ventas.bson`, 5 394 994 bytes |
| Metadata | `/tmp/backup_tienda_final_20261217/BDventas/Ventas.metadata.json`, 1 385 bytes |
| Copia persistente en el host | `evidencias/mongodb/backup_tienda_final_20261217/` |
| Documentos restaurados/verificados | 50 000 / 50 000 |
| Base destino | `BDventas_prueba_final_20261217.Ventas` |
| Indices restaurados | `_id_`, `idx_ventas_idcliente`, `idx_ventas_estado_fecha`, `idx_ventas_fecha` |

El log de una ejecucion anterior usando `--nsFrom`/`--nsTo` sobre la ruta
directa al `.bson` reporto duplicados en `BDventas.Ventas`. La prueba exitosa
documentada aqui usa `--db` y `--collection` explicitos y destino aislado.

### Capturas adjuntas

![Captura 01](../../recursos/mongodb/act4-7/01.png)
![Captura 02](../../recursos/mongodb/act4-7/02.png)
![Captura 03](../../recursos/mongodb/act4-7/03.png)
![Captura 04](../../recursos/mongodb/act4-7/04.png)

