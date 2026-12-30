# Lógica del sistema

Punto de entrada para entender o modificar Anivermaru. Describe el código de la versión 1.20.0. Si un dato cambia, actualiza el documento en el mismo commit.

| Documento | Cuándo leerlo |
| --- | --- |
| [guardado-y-nube.md](guardado-y-nube.md) | Vas a guardar un dato nuevo, tocar la sincronización o investigar un progreso perdido |
| [economia.md](economia.md) | Vas a dar, cobrar o convertir monedas o fichas |
| [lucky-palace.md](lucky-palace.md) | Vas a tocar el tragamonedas, los raspes, la ruleta o los premios |
| [miau-invaders.md](miau-invaders.md) | Vas a tocar jefes, disparos, enemigos o el arte de Miau Invaders |
| [marus-vs-zombies.md](marus-vs-zombies.md) | Vas a tocar oleadas, defensores, zombis, poderes o el arte de Marus vs Zombies |
| [bomber-miau.md](bomber-miau.md) | Vas a tocar arenas, IA, controles, gatos o premios de Bomber Miau |
| [tiempo-real.md](tiempo-real.md) | Vas a tocar el multijugador en tiempo real o crear otro juego en línea |
| [casita.md](casita.md) | Vas a tocar los cuartos, la decoración o los menús de cuidado |
| [block-blaster.md](block-blaster.md) | Vas a tocar Block Blaster |
| [wordlady.md](wordlady.md) | Vas a tocar Wordlady o sus palabras |
| [musica.md](musica.md) | Vas a agregar canciones o cambiar cuándo suenan |
| [sobres.md](sobres.md) | Vas a tocar la apertura de sobres o las escenas celestiales |
| [bloc.md](bloc.md) | Vas a tocar notas, fotos o dibujos de Nuestro bloc |
| [componentes-compartidos.md](componentes-compartidos.md) | Vas a mostrar monedas, una pausa, una elección de gato, teclas o textos nuevos |
| [agregar-un-juego.md](agregar-un-juego.md) | Vas a crear un juego o una pantalla nueva |
| [pruebas-y-actualizaciones.md](pruebas-y-actualizaciones.md) | Vas a probar en el computador, publicar en GitHub Pages o tocar actualizaciones APK |

## Mapa de la app

- `lib/home.dart`: las cuatro pestañas (Inicio, Sobres, Colección y Nuestro bloc) y el lanzamiento de juegos (`_launchGame`, `_play`).
- `lib/home_catalog.dart`: lista única de juegos visibles, con su ruta, textos y colores.
- `lib/our_corner_today.dart`: «Nuestro rincón hoy», con la última nota del bloc y la cuenta al próximo día 21 (`maruversary.dart`).
- `lib/store.dart`: `GameStore`, el estado compartido (monedas, cartas, notas, bloques).
- `lib/progress_sync.dart`: copia del progreso en Firestore.
- `lib/game_audio.dart`: efectos (`GameSfx`) y música por escena.
- `lib/motion_accents.dart`: destellos reutilizables.

## Juegos

| Juego | Ruta | Código | Guardado propio |
| --- | --- | --- | --- |
| Block Blaster | `/blocks` | `game.dart`, `block_blaster_stage.dart`, `block_blaster_screen.dart` ([guía](block-blaster.md)) | dentro de `rincon.v1` |
| Wordlady | `/wordle` | `wordle.dart` ([guía](wordlady.md)) | `wordle.*` |
| Candy Churu Cat | `/sweet` | `match3.dart`, `sweet_levels.dart`, `sweet_screen.dart` ([niveles](candy-churu-cat.md)) | `sweet.*` |
| Ascenso Maruzon | `/leap` | `leap.dart`, `leap_screen.dart` | `leap.*` |
| Miau Invaders | `/space-invaders` | `space_invaders/` | `space.*` |
| Marus vs Zombies | `/marus-zombies` | `marus_zombies/` ([guía](marus-vs-zombies.md)) | `marusZombies.v1` |
| Fútbol de patitas | `/goal` | `football_game.dart`, `football_screen.dart` | dentro de `rincon.v1` |
| Bomber Miau | `/bomber` | `bomber/` ([guía](bomber-miau.md), [tiempo real](tiempo-real.md)) | dentro de `rincon.v1` |
| Lucky Palace | `/lucky-palace` | `lucky_palace/` | base local del casino |
| Patita de la Suerte | `/lucky-palace/scratch` | `lucky_palace/scratch/` | base local del casino |
| Uncanny Cat Golf | `/uncanny-golf` | `uncanny_golf/`, `UncannyStore.kt` y Godot en `android/`; se descarga aparte ([detalle](pruebas-y-actualizaciones.md#uncanny-cat-golf-se-descarga-aparte)) | propio de Godot, solo Android |

El ranking global acepta ocho juegos; la lista está en [guardado-y-nube.md](guardado-y-nube.md). Agregar otro exige cambiar `highscore_outbox.dart` **y** las reglas de Firestore.

## Publicación

Un push a `main` que toque `app/**` (excluyendo `app/docs/**`, `app/.agents/**` y archivos `.md`) inicia dos flujos en paralelo:

- `.github/workflows/android-release.yml`: pruebas, emuladores Firebase, compilación y firma de la APK ARM64, parches `.patch` y publicación en GitHub Releases.
- `.github/workflows/web-pages.yml`: las mismas pruebas de la app, compilación web con `--base-href "/App_Aniversario/"` (sin `canvaskit/` local) y publicación automática en GitHub Pages (`https://renatolv.github.io/App_Aniversario/`).

Ambos usan `.github/workflows/pruebas-app.yml` (análisis y suite en dos grupos simultáneos). Cómo se reparte el trabajo está en [pruebas-y-actualizaciones.md](pruebas-y-actualizaciones.md).

Trabaja en una rama y prueba en PC y en un teléfono antes de unirla a `main`. Si cambiaste reglas o `app/functions/`, despliégalas en Firebase antes de publicar (`firebase deploy --only "firestore,storage,database,functions" --project cumplemes`).
