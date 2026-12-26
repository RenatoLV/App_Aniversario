# Wordlady

Todo está en `lib/wordle.dart`.

- **Respuestas:** `wordleAnswers`, unas 700 palabras comunes. `_bag` no repite ninguna hasta que salen todas.
- **Intentos válidos:** `assets/wordle_expanded.txt`. Ya contiene las palabras de cinco letras de los dos diccionarios Hunspell, que siguen en el repositorio pero no viajan en la app.
- **Palabra del día:** `wordleDailyAnswer` la calcula con la fecha, igual para los dos mientras usen la misma versión. Cambiar la lista cambia la palabra de hoy.
- **Ronda en espera:** al jugar la palabra del día, la partida libre queda en `parked` y vuelve al terminar.
- **Diccionario:** si no carga, aparece «Reintentar» y la ronda guardada se conserva.
- **Copiar resultado:** está en el cierre (`_CopyResult`) y confirma en el mismo botón, porque un aviso inferior quedaría detrás.
- **Pistas:** dos gratis por día; después cuestan 50 y piden confirmación.

- **Giro:** al enviar, las letras giran de izquierda a derecha y el teclado se colorea después, para no adelantar la pista. El panel final espera ese giro solo si la fila se acaba de jugar.
- **Cuaderno chileno de Lady:** en Estadísticas. Junta los chilenismos que salieron como respuesta o que escribió el jugador, con su significado.

- **Racha:** `wordle-streak` aparece desde dos victorias seguidas.
- **Logros del cuaderno:** 15, 40 y todos los chilenismos.

## Guardado

`wordle.v1` guarda la ronda, `wins`, `stats` (racha e intentos desde la 1.17), `dailyDone`, `parked` y `notebook`. Una versión anterior ignora las claves nuevas y las descarta al guardar; las victorias se mantienen.

Para agregar una palabra, súmala a `_moreWords`; si es un chilenismo, a `_chileanWords` con su significado, que aparece al terminar la ronda.
