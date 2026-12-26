# Bomber Miau

Duelo de dos gatos en una arena de 11 × 13. Código en `lib/bomber/`; servidor en `functions/bomber_*.cjs`.

| Archivo | Qué hace |
| --- | --- |
| `bomber_simulation.dart` | Reglas y movimiento; local contra la IA o reflejo de la sala en línea |
| `bomber_ai.dart` | Rival en tres niveles: Fácil, Normal y Difícil |
| `bomber_network.dart` | Sala de Realtime Database y llamadas al servidor |
| `bomber_match.dart` | Partida, marcador, resultado y opciones |
| `bomber_screen.dart` | Menú con vista previa viva |
| `bomber_controls.dart` | Palanca, flechas, botón de bomba y preferencias |
| `bomber_painter.dart`, `bomber_art.dart` | Arena, bombas, fuego y poderes |
| `bomber_cats.dart` | Cómo camina el gato |

## Los gatos

Maru y Lady son **el mismo modelo en todos los juegos**: el de `lib/cat_character.dart`, con la ropa de la casita. Bomber usa `WalkingCatPainter`, que solo le agrega el paso. Milo y Nube son ese modelo con otro pelaje. No dibujes gatos aparte para un juego.

## Controles

- El gato avanza en cuatro direcciones a velocidad completa y puede pedir el giro antes de llegar a la esquina.
- La palanca aparece donde se apoya el pulgar. En Opciones hay flechas fijas (>= 48 px) y modo zurdo. En PC/web se usan `WASD`/flechas, `Espacio` y `Esc` (opciones).
- Las preferencias viven en `bomber.settings`, solo en ese teléfono.
- `_PlayerCard` muestra también los poderes temporales activos (`paw`, `box`, `cake`) con su tiempo restante.
- Salir de un duelo en curso pide confirmar, porque cuenta como rendirse. Contra la IA, las opciones detienen también la música.

## IA

Cada nivel cambia el ritmo, la reacción, la espera entre bombas y si busca o encierra. Toda la dificultad está en `BomberLevel`. `test/bomber_play_test.dart` comprueba que cada nivel le gane con claridad al anterior.

## Muerte Súbita

En los últimos 45 s (`suddenDeath`) el borde se cierra casilla por casilla, con 1,5 s de aviso (`closeWarning`) y un bloque propio de cada arena. La IA evita las casillas marcadas.

En línea la aplica `functions/bomber_engine.cjs` y el cliente solo la dibuja. Cada sala nueva lleva `suddenDeath: true`; una creada antes del despliegue no la trae y termina como siempre. Las cifras están repetidas en `config` y en `BomberConfig`: cámbialas en los dos lados.

## Revancha

La revancha abre una sala nueva y la anota en la anterior (`rematch`); la nueva recuerda de dónde viene (`rematchOf`). Si quien la pidió cancela o sale, el servidor borra esa marca para que el rival no entre a una sala vacía.

## Resultado

Celebra tu propio gato con su ropa. Las cifras (bombas, cajas, poderes y tiempo) salen de `bombsPlaced`, `cratesBroken` y `powersTaken`.

## Premios

`rewardBomber(partida, coins, won, winCoins: ...)` guarda un solo registro (`bomberClaim`) y paga la diferencia: contra la IA usa `BomberLevel.winCoins` (90 / 150 / 220) y en línea 150. Los recibos antiguos se resumen al abrir la app.

## Servidor

El tamaño del tablero está en `functions/bomber_engine.cjs` y en `BomberConfig` (11 × 13; Azotea lunar abre dos filas simétricas). El emparejamiento usa una sola cola (`bomberLobby`) que sortea entre las arenas elegidas; durante la espera puedes practicar contra la IA conservando tu lugar, al rechazar una invitación se cierra la sala y al terminar hay revancha directa con el mismo rival (`action: 'rematch'`). El cliente dibuja el tamaño que manda la sala, así que funciona aunque las funciones desplegadas sigan en 13 × 15.

La red se explica en [tiempo-real.md](tiempo-real.md).
