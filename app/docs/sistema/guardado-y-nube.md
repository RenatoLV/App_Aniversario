# Guardado y nube

## Dónde vive cada dato

| Lugar | Contenido | ¿Se copia a la nube? |
| --- | --- | --- |
| `SharedPreferences`, claves de `ProgressSync.keys` | Monedas, cartas, ropa, misiones diarias (`daily`), hierba gatera (`catnip`), récords y campañas | Sí |
| `SharedPreferences`, otras claves | Volumen, tamaño de tablero, ciudad del patio, bolsa sin repetir de Wordlady (`wordle.bag`) | No |
| `lib/local_vault.dart` (en web, IndexedDB `anivermaru-vault-v1`) | Fotos pendientes del bloc y copias de recuperación | No |
| Base sembast `lucky-palace-local-v1` | Fichas, recibos, raspes y ruleta | No |
| Firestore `spaces/*` y Storage | Notas, fotos y dibujos del bloc | Es su origen compartido. Las reglas solo aceptan fotos guardadas bajo la misma nota |

`rincon.v1` es el guardado principal: lo escribe `GameStore.save()` como un solo JSON.

## Reglas

1. **Lo local va primero.** La app guarda en el dispositivo y después sube. Nunca esperes la red para confirmar una acción.
2. **Toda clave nueva que deba sobrevivir a un cambio de teléfono va en `ProgressSync.keys`.** `test/progress_sync_test.dart` pide además un valor de ejemplo por clave.
3. **Un respaldo antiguo no trae las claves nuevas.** `_restore` borra la clave local cuando falta en el respaldo. Las claves `space.*` están exceptuadas; haz lo mismo con las que agregues.
4. **Máximo 850.000 bytes.** Por encima, la subida falla con «Guardado demasiado grande» y no se copia nada. No guardes un registro permanente por cada moneda o disparo.
5. **Dos dispositivos con avances distintos generan un conflicto.** La persona elige qué versión conservar y no se suman monedas.
6. **Cada cuenta tiene su guardado.** Al cambiar de cuenta, el progreso anterior se archiva por UID.

7. **Lo pesado va en `local_vault.dart`.** El navegador da unos 5 MB en total a `SharedPreferences`; si se llenan, no se guarda nada.
8. **El bloc y el progreso fallan por separado.** Una foto que no cabe deja su aviso en `muralError` y las monedas se guardan igual.

## Cuándo se sube

- Al abrir la app, volver del juego, volver a la app, dejarla en segundo plano y cerrar sesión.
- Jugando, como máximo una vez por minuto (`ProgressSync.uploadInterval`).
- `ProgressSync` recuerda la última revisión leída o escrita: el eco de su propia subida no provoca otra lectura. Un cambio de otro teléfono trae una revisión distinta y sí se revisa.

## Clasificaciones

| Juego (`game`) | Récord local | Unidad |
| --- | --- | --- |
| `blocks-v1`, `candy-churu-cat`, `ascenso-maruzon`, `miau-invaders` | Mejor puntaje | puntos |
| `wordlady`, `bomber-miau` | Total ganado | victorias |
| `marus-zombies` | Suma de estrellas | estrellas |
| `football` | Mejor racha | goles seguidos |

`HighscoreOutbox` envía cada récord una vez. El nombre sale siempre de `players/{uid}.nickname`; sin apodo, el récord espera y nunca se publica el nombre de Google.

La tabla (`GameLeaderboardDialog`) lee `Backend.watchHighscores`. Una caché vacía no cuenta como «sin récords»: `confirmedHighscores` espera al servidor y a los 12 s avisa que no hay conexión. «Reintentar» envía primero los récords pendientes (`syncScoresNow`) y después consulta; sin cuenta aparece «Iniciar sesión».

Estas consultas necesitan los índices de `firestore.indexes.json`. `firestore:rules` **no** los despliega; usa `firestore` completo o `firestore:indexes`. Sin ellos fallan las clasificaciones, los intercambios y las solicitudes del bloc.

## Intercambios

Al aceptar, el servidor cambia el guardado de ambos y, si ya compartían su vitrina, también `card_collections`, en la misma transacción. `pullAfterTrade()` trae la carta sin preguntar solo si aquí no cambió nada desde la última sincronización; si cambió, queda la revisión de siempre.

## Sumar un juego

Agrégalo en `HighscoreOutbox`, en `leaderboardUnit`, con `showLeaderboard` en el catálogo y en `validScore()` de `firestore.rules`. **Despliega las reglas antes de publicar la app**; si no, el servidor rechaza ese récord y queda pendiente.

## Probar contra emuladores

En una terminal, desde `app/`:

```powershell
firebase emulators:start --project demo-cumplemes --only auth,firestore,database,storage,functions
```

En otra:

```powershell
node tool/firebase_tests/run_client.cjs
```

Compila el código real de la app, lo abre en un navegador sin ventana y usa cuentas de mentira. El proyecto `demo-*` no existe en Google, así que nada llega a producción.

## Recibos

`gameRewards` contiene los identificadores ya pagados y vive dentro de `rincon.v1`. `_trimReceipts` borra los más antiguos de los premios que ya no pueden repetirse; si agregas otro tipo de recibo, revisa si también debe recortarse.

| Situación | Método |
| --- | --- |
| Premio único o que puede reintentarse | `rewardGameCoins(id, monto)` |
| Cobro que puede reintentarse | `debitOnce(recibo, monto)` |
| Monedas de una partida que no se restaura | `collectLeapCoins(monto)`, sin recibo |
| Total acumulado de una campaña | `rewardMarusCoins(total)`, paga solo la diferencia |

Candy paga con `rewardSweet(tablero, blasts, won)`: guarda un solo registro (`sweetClaim`) con lo ya pagado del tablero actual, y al abrir convierte los recibos antiguos.

Bomber hace lo mismo con `rewardBomber(partida, coins, won)` y `bomberClaim`.
