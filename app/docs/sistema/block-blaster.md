# Block Blaster

| Archivo | Contenido |
| --- | --- |
| `lib/game.dart` | Reglas: piezas, líneas, puntos y monedas |
| `lib/block_blaster_screen.dart` (`BlockScreen`) | Pantalla, arrastre y guardado |
| `lib/block_blaster_stage.dart` | Tablero, efectos, gatos y puntaje animado |

## Reglas

- 15 piezas. Las tres de una bandeja nunca son idénticas.
- Puntos: 10 por casilla; 100, 300, 600 o 1.000 por una a cuatro líneas juntas (`linePoints`); 500 por dejar el tablero vacío.
- La racha aguanta tres piezas sin línea (`streakTurns`); las patitas junto a «Racha» muestran cuántas quedan. Desde la segunda línea suma 75 por nivel, hasta 8.

## Efectos

- Cada jugada crea un `BlockMove` con todo lo que hay que mostrar. Las animaciones conviven: jugar rápido no corta la anterior.
- `BlockFx` es el reloj. Solo corre mientras queda algo que mostrar.
- **Colocar una pieza no mueve el tablero:** solo los bloques puestos se asientan. El empujón (`push`) aparece desde dos líneas, dura 0,3 s y no pasa de 4 px.
- Una o dos líneas: una pata por línea la barre. Tres o más: Maru y Lady saltan al tablero.
- `blockStages` cambia el color del tablero al pasar 1.000, 2.500, 5.000 y 10.000 puntos. No cambia la dificultad.
- Con animaciones reducidas quedan los textos y un desvanecido corto.

## Arrastre y bandejas

- La pieza flota 48 px sobre el dedo; con ratón va directo en el puntero desde el primer arrastre y muestra vista previa al pasar sobre el tablero. Al tocar una casilla sin espacio exacto, busca la posición más cercana que cubra esa casilla.
- `BlockGhost.snap` la lleva a la casilla libre más cercana, hasta 0,85 casillas. Las líneas que se completarían se encienden antes de soltar. Una pieza apagada en la bandeja no cabe en ningún lugar.
- Al recargar la bandeja (`refill()`), si existe alguna pieza jugable para el tablero actual, se garantiza al menos una colocable.
- En pantallas anchas (>= `minimumSplitWidth`) abre directo en vista extendida salvo preferencia guardada.

- El área que recibe la pieza es más grande que el tablero, para poder llegar a las filas y columnas del borde.

## Cuidado

Las piezas se guardan por su posición en `BlockGame.shapes`. Una versión anterior rechaza una partida guardada con una pieza que no conoce, así que las formas nuevas van al final de la lista. Las piezas 7 a 15 llegaron después de la 1.16.0: si alguien sigue con esa versión y recibe una partida con ellas, solo se reinicia ese tablero; monedas y récord se conservan.

`BlockGame.beaten` guarda si la partida ya superó el récord. Así, cerrarla y volver no repite ni pierde ese aviso.
