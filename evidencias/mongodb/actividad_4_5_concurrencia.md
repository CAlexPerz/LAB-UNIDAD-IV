# Actividad 4.5: concurrencia controlada en MongoDB

## Objetivo

Observar actualizaciones atomicas concurrentes sobre un documento usando
`$inc`. Esta prueba no modela deadlocks ni una transaccion multidocumento.

## Preparacion

Conecta dos sesiones `mongosh` a `BDventas`. Usa un documento exclusivo para
esta prueba; la inicializacion reinicia solo ese contador. El documento
existente `contador-lab` (valor 6) se conservo sin cambios:

```javascript
use("BDventas")
db.PruebaConcurrencia.replaceOne(
  { _id: "verificacion-100-incrementos-20261217" },
  { _id: "verificacion-100-incrementos-20261217", valor: 0 },
  { upsert: true }
)
```

## Ejecucion concurrente

Desde ambas sesiones, ejecuta el mismo comando una cantidad conocida de veces:

```javascript
db.getSiblingDB("BDventas").PruebaConcurrencia.updateOne(
  { _id: "verificacion-100-incrementos-20261217" },
  { $inc: { valor: 1 } }
)
```

Por ejemplo, si cada sesion confirma `N` actualizaciones, el valor final
esperado es `2 * N`. No lances un bucle sin limite ni uses datos de ventas para
esta prueba.

En la ejecucion registrada, cada sesion repitio este bloque 50 veces con una
pausa breve para permitir solapamiento:

```javascript
for (let i = 0; i < 50; i++) {
  db.getSiblingDB("BDventas").PruebaConcurrencia.updateOne(
    { _id: "verificacion-100-incrementos-20261217" },
    { $inc: { valor: 1 } }
  )
  sleep(15)
}
```

## Verificacion y analisis

```javascript
db.PruebaConcurrencia.findOne({
  _id: "verificacion-100-incrementos-20261217"
})
```

Registra el numero de actualizaciones confirmadas por cada sesion, el valor
final y cualquier error. Explica que cada incremento de un documento es
atomico; no confundas este resultado con garantias de aislamiento
multidocumento.

| Sesion | Incrementos confirmados |
|---|---:|
| A | 50 |
| B | 50 |
| Total esperado | 100 |
| Valor observado | 100 |

Para no reiniciar el contador que ya existia (`contador-lab`, valor 6), la
prueba documentada uso el documento aislado
`_id: "verificacion-100-incrementos-20261217"`. Ambas sesiones completaron sus
50 updates sin errores y la consulta final devolvio `valor: 100`. Se dejo ese
documento como evidencia; no se modificaron ventas.

### Capturas adjuntas

![Captura 01](../../recursos/mongodb/act4-5/01.png)
![Captura 02](../../recursos/mongodb/act4-5/02.png)

