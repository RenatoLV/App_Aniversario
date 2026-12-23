# Guardado y nube

## Dónde vive cada dato

| Lugar | Contenido | ¿Se copia a la nube? |
| --- | --- | --- |
| `SharedPreferences`, claves de `ProgressSync.keys` | Monedas, cartas, ropa, récords y campañas | Sí |
| `SharedPreferences`, otras claves | Volumen, tamaño de tablero, ciudad del patio | No |
| Base sembast `lucky-palace-local-v1` | Fichas, recibos, raspes y ruleta | No |
| Firestore `spaces/*` y Storage | Notas, fotos y dibujos del bloc | Es su origen compartido |

`rincon.v1` es el guardado principal: lo escribe `GameStore.save()` como un solo JSON.

## Reglas

1. **Lo local va primero.** La app guarda en el dispositivo y después sube. Nunca esperes la red para confirmar una acción.
2. **Toda clave nueva que deba sobrevivir a un cambio de teléfono va en `ProgressSync.keys`.** `test/progress_sync_test.dart` pide además un valor de ejemplo por clave.
3. **Un respaldo antiguo no trae las claves nuevas.** `_restore` borra la clave local cuando falta en el respaldo. Las claves `space.*` están exceptuadas; haz lo mismo con las que agregues.
4. **Máximo 850.000 bytes.** Por encima, la subida falla con «Guardado demasiado grande» y no se copia nada. No guardes un registro permanente por cada moneda o disparo.
5. **Dos dispositivos con avances distintos generan un conflicto.** La persona elige qué versión conservar y no se suman monedas.
6. **Cada cuenta tiene su guardado.** Al cambiar de cuenta, el progreso anterior se archiva por UID.

## Recibos

`gameRewards` contiene los identificadores ya pagados y vive dentro de `rincon.v1`, así que crece para siempre.

| Situación | Método |
| --- | --- |
| Premio único o que puede reintentarse | `rewardGameCoins(id, monto)` |
| Cobro que puede reintentarse | `debitOnce(recibo, monto)` |
| Monedas de una partida que no se restaura | `collectLeapCoins(monto)`, sin recibo |
| Total acumulado de una campaña | `rewardMarusCoins(total)`, paga solo la diferencia |

Candy paga con `rewardSweet(tablero, blasts, won)`: guarda un solo registro (`sweetClaim`) con lo ya pagado del tablero actual, y al abrir convierte los recibos antiguos.

Bomber (un recibo cada 5 monedas) todavía agrega recibos por partida. Conviene agruparlos antes de aumentar sus premios.
