# Candy Churu Cat

- `match3.dart`: reglas puras, sin Flutter. La pantalla reproduce sus cuadros.
- `sweet_levels.dart`: los 20 niveles, con mapa, movimientos y objetivos.
- `sweet_screen.dart` y `sweet_effects.dart`: pantalla y animaciones.

## Agregar o cambiar un nivel

Edita `sweetLevels`. El mapa son 9 filas de 9 caracteres:

| Carácter | Casilla |
| --- | --- |
| `.` | premio |
| `1` `2` | gelatina de una o dos capas |
| `f` `F` | glaseado de una o dos capas |
| `a` `b` | glaseado y gelatina, ambos de una o de dos capas |
| `l` `k` | premio atado, sin gelatina o con una capa |
| `c` | chocolate |
| `#` | hueco |
| `u` | churu |

Objetivos: `jelly`, `frosting` y `churu` piden todo lo que trae el mapa; `collect(color, cantidad)` y `score(puntos)` fijan su meta. Un nivel puede tener varios y se gana al cumplirlos todos. Si el mapa trae gelatina o churus, el nivel debe pedirlos: `test/sweet_levels_test.dart` lo comprueba.

Después del nivel 20 aparece el cierre de campaña y el selector para repetir niveles (sin sumar potenciadores extra al rejugar uno ya superado) o seguir en modo infinito, que repite los mapas desde el 5 con dos movimientos menos por vuelta y un mínimo de 15. Ganar otra vez el 20 lleva al nivel infinito más alto alcanzado.

## Estrellas

`SweetGame.stars` da una por ganar, dos si sobra un décimo de los movimientos y tres si sobra un cuarto. Se cuentan los que quedaban al cumplir el objetivo (`spareMoves`), antes del remate final.

## Reglas que conviene no romper

- Las fichas caen rectas. Solo se deslizan en diagonal bajo un obstáculo (`_covered`).
- Las fusiones especiales conservan sus rayos en `sweet_effects.dart`, y mezclar el tablero (`_fillStable`) nunca sobreescribe bombas existentes ni borra especiales al martillar fichas atadas.
- Una oleada quita el glaseado (o el chocolate) **o** la gelatina de una casilla, nunca ambos: la gelatina de abajo espera la siguiente.
- Los rayos y las explosiones dañan solo sus casillas. Únicamente las combinaciones y el ovillo salpican a los obstáculos vecinos (`splashes` en `_clear`).
- Durante la fiesta de movimientos sobrantes existe un botón «Saltar» para pasar directo al resultado.
- El churu no combina, no se rompe y no se mueve al mezclar. Sale por la casilla más baja de su columna que no sea hueco. Si está justo encima, se puede empujar sin combinar.
- No dejes un hueco en medio de la columna de un churu: queda atascado sobre él.
- Una partida guardada sin `rules` es anterior a estos mapas y conserva su objetivo de gelatina.
- El churu se guarda en su propio campo (`u`), porque la versión 1.12.4 descarta tableros con colores desconocidos.
