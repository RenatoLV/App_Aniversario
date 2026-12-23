# Lógica del sistema

Punto de entrada para entender o modificar Anivermaru. Describe el código de la versión 1.13.0. Si un dato cambia, actualiza el documento en el mismo commit.

| Documento | Cuándo leerlo |
| --- | --- |
| [guardado-y-nube.md](guardado-y-nube.md) | Vas a guardar un dato nuevo, tocar la sincronización o investigar un progreso perdido |
| [economia.md](economia.md) | Vas a dar, cobrar o convertir monedas o fichas |
| [lucky-palace.md](lucky-palace.md) | Vas a tocar el tragamonedas, los raspes, la ruleta o los premios |
| [agregar-un-juego.md](agregar-un-juego.md) | Vas a crear un juego o una pantalla nueva |

## Mapa de la app

- `lib/home.dart`: las cuatro pestañas (Inicio, Sobres, Colección y Nuestro bloc) y el lanzamiento de juegos (`_launchGame`, `_play`).
- `lib/home_catalog.dart`: lista única de juegos visibles, con su ruta, textos y colores.
- `lib/store.dart`: `GameStore`, el estado compartido (monedas, cartas, notas, bloques).
- `lib/progress_sync.dart`: copia del progreso en Firestore.
- `lib/game_audio.dart`: efectos (`GameSfx`) y música por escena.
- `lib/motion_accents.dart`: destellos reutilizables.

## Juegos

| Juego | Ruta | Código | Guardado propio |
| --- | --- | --- | --- |
| Block Blaster | `/blocks` | `game.dart`, `home.dart` | dentro de `rincon.v1` |
| Wordlady | `/wordle` | `wordle.dart` | `wordle.*` |
| Candy Churu Cat | `/sweet` | `match3.dart`, `sweet_levels.dart`, `sweet_screen.dart` ([niveles](candy-churu-cat.md)) | `sweet.*` |
| Ascenso Maruzon | `/leap` | `leap.dart`, `leap_screen.dart` | `leap.*` |
| Miau Invaders | `/space-invaders` | `space_invaders/` | `space.*` |
| Marus vs Zombies | `/marus-zombies` | `marus_zombies/` | `marusZombies.v1` |
| Fútbol de patitas | `/goal` | `football_game.dart`, `football_screen.dart` | dentro de `rincon.v1` |
| Bomber Miau | `/bomber` | `bomber/` | dentro de `rincon.v1` |
| Lucky Palace | `/lucky-palace` | `lucky_palace/` | base local del casino |
| Patita de la Suerte | `/lucky-palace/scratch` | `lucky_palace/scratch/` | base local del casino |
| Uncanny Cat Golf | `/uncanny-golf` | `uncanny_golf/`, proyecto Godot en `android/` | propio de Godot, solo Android |

El ranking global acepta solo `blocks-v1`, `wordlady`, `candy-churu-cat` y `ascenso-maruzon`. Agregar otro exige cambiar `highscore_outbox.dart` **y** las reglas de Firestore.

## Publicación

Un push a `main` que toque `app/**` inicia `.github/workflows/android-release.yml`. Quedan excluidos `app/docs/**`, `app/.agents/**` y los `.md`. Trabaja en una rama y prueba en un teléfono antes de unirla.
