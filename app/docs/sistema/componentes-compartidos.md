# Componentes compartidos y textos

Antes de dibujar una moneda, una pausa o una elección de gato, usa estas piezas. Un cambio en ellas llega a todos los juegos.

## Monedas (`lib/coin_badge.dart`)

| Pieza | Uso |
| --- | --- |
| `CoinBadge(monedas)` | Saldo junto a la moneda. `dark` para fondos oscuros, `framed: false` sin la cápsula |
| `CoinLabel('Pista · ', 50)` | Texto que termina en un monto, como el precio de un botón. Baja de línea con el texto |
| `CoinIcon` | Solo la moneda (`assets/moneda.webp`) |
| `coinsText(1250)` | «1.250 monedas»; con 1 dice «1 moneda» |
| `chileanNumber(1234567)` | «1.234.567» |

No uses el emoji de moneda ni `Icons.monetization_on`. Las tres piezas con monto ya entregan el texto completo al lector de pantalla.

## Pausa y opciones (`lib/game_pause_sheet.dart`)

- `GamePauseActions`: Reanudar, Sonido y música, Reiniciar y Salir, siempre en ese orden y de 48 px o más.
- `GamePauseSheet`: tarjeta sobre el juego detenido. `children` recibe lo propio de cada juego y `hint`, sus teclas.
- `showGameOptions`: la misma tarjeta como diálogo, para juegos por turnos que no tienen nada que detener.

`onRestart` nulo esconde el botón:

| Juego | Reiniciar |
| --- | --- |
| Ascenso, Miau Invaders | Empieza otra partida; el récord ya queda guardado |
| Marus vs Zombies | Pide confirmar, paga lo ganado, cierra la partida (`abandon`) y abre el mismo nivel |
| Bomber | Solo sin conexión. En línea el juego no se detiene |
| Block Blaster, Candy | Desde Opciones (`Esc`) |
| Fútbol, Wordlady | No hay: Fútbol libre no termina, la tanda se repite desde su resultado y Wordlady cambiaría la palabra gratis |

Un reinicio desde la pausa debe llamar `GameAudio.pauseGame(false)`; si no, la música queda detenida.

## Sonido

`AudioSettingsButton` va en la barra y `AudioSettingsButton.labelled` en menús. Su icono muestra silencio cuando no se puede oír nada: efectos y música apagados **o** con volumen cero (`AudioSettingsButton.silent`).

## Elegir gato (`lib/cat_selector.dart`)

`CatSelector` muestra a Maru y Lady con la ropa y limpieza de `CatCareScope`. `big` pone el retrato arriba, `dark` es para fondos oscuros y `portrait` cambia el dibujo (Miau Invaders los muestra en su nave). `onSelected` nulo bloquea la elección.

## Otras piezas

| Pieza | Uso |
| --- | --- |
| `paintPawMark` (`paw_art.dart`) | Toda huella dibujada en un `Canvas` |
| `CardMedia(framed: true)` | Una carta suelta, con borde de foto |
| `HouseWindowView`, `WindowLandscape` (`cat_room.dart`) | Ventana con la hora y el clima reales |
| `casinoOutfit` | Ropa de la casita con el traje VIP de respaldo |
| `KeepMemoryButton` (`bloc_stickers.dart`) | «Guardar recuerdo en Nuestro bloc» |
| `PressScale`, `PopOnRise` (`juice.dart`) | Tarjeta que cede al tocarla y cifra que salta al subir |
| `ConfettiOnce`, `paintConfetti`, `paintSpark`, `WanderingGlint` (`juice.dart`) | Confeti, chispa y destello. Respetan «reducir animaciones» |
| `LeaderboardPlace` (`game_leaderboard.dart`) | Puesto en una clasificación, con podio del 1 al 3 |
| `plainText` (`text_search.dart`) | Búsquedas sin distinguir tildes ni mayúsculas |
| `AppUpdateDot` (`app_updates.dart`) | Punto sobre `⋮` cuando hay una versión nueva |

## Teclado y pantallas anchas (`lib/pc_controls.dart`)

- `Esc` pausa, o abre las opciones si el juego es por turnos. Usa `EscapeShortcut` si la pantalla no maneja ya su teclado.
- `EscapeToLeave` vuelve atrás con `Esc` en pantallas que no son una partida.
- `KeyboardHint` escribe las teclas solo en Windows, macOS y Linux, también dentro del navegador. En un teléfono no ocupa espacio.
- Una escena dibujada no debe estirarse con la ventana: el patio llega a 760 px y Fútbol mantiene el marcador junto a la cancha. Colección usa hasta 1120 px y cinco columnas.

## Pantallas y tacto

- En una ventana horizontal de 840 px o más, `RinconHome` usa una barra lateral en vez de la inferior.
- Las listas se arrastran también con el mouse; la conducta está en `RinconApp`, no la repitas por pantalla.
- `MenuSwipe` cambia de pestaña solo desde la barra superior: más abajo compite con el desplazamiento.
- Un área que se dibuja movida (`Transform.translate`) lleva el `GestureDetector` adentro; si queda afuera, se toca donde ya no está.
- Un botón propio con `GestureDetector` necesita `MouseRegion` con cursor de mano.
- Un tamaño calculado con la pantalla lleva un mínimo: en pantalla dividida puede dar negativo o cero.

`test/wave_seven_test.dart` recorre las pantallas en 320 × 640 al 200 %, 390 × 844 y 1024 × 768.

## Español de Chile

| Usa | En vez de |
| --- | --- |
| costo | coste |
| toca, mantén presionado | pulsa, mantén pulsado |
| arco, arquero, pelota | portería, portero, balón |
| lentes, corbatín | gafas, pajarita |
| Viejito Pascuero | Papá Noel |
| zapallito | calabacita |
| Churu | Churú |

`test/wave_four_test.dart` revisa este glosario en `lib/`. Cambia solo lo que se lee: las claves guardadas y los IDs no se tocan.
