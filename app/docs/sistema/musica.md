# Música

`assets/audio/music/tracks.json` lista las canciones de cada escena y `GameAudio` elige.

- Cambia al abrir la app, al entrar a un juego, al volver al menú y al terminar cada canción. Pausar o ir a otra app no la cambia.
- Cada escena tiene su ronda (`OpeningBag`): suenan todas antes de repetir. La ronda se guarda en el teléfono (`audio.songs.<escena>`).
- Dos escenas pueden compartir canciones; `avoid` impide que la misma suene al pasar de una a otra.

Para agregar una, copia el MP3 en `assets/audio/music/` y súmalo a `tracks.json`. Cada escena necesita al menos dos.

Bomber y Fútbol tienen escena propia, armada con canciones que ya estaban en la app.

## Efectos

Los sonidos de `GameSfx` están en `assets/audio/`. Bomber, Fútbol, el raspado, el error y la racha se generan con `tool/create_play_sfx.py`, sin grabaciones ajenas.

## Efectos cortos

En Android, los que se repiten mucho (`_frequent` en `lib/game_audio.dart`) usan el modo de baja latencia: el sonido queda cargado y parte al tiro. Suenan como máximo seis en 100 ms y todos se liberan al volver al menú. En el navegador hay hasta ocho reproductores. En iPhone el navegador ignora el volumen, así que las canciones cambian sin fundido.
