# Nuestro bloc

`lib/bloc_board.dart` dibuja el mural, `lib/store.dart` lo guarda en el teléfono y `lib/backend.dart` habla con Firebase.

| Dato | Dónde queda |
| --- | --- |
| Texto, posición y tamaño | Firestore, `spaces/{espacio}/notes/{nota}` |
| Fotos y dibujos | Storage, `spaces/{espacio}/notes/{nota}/{versión}` |
| Copia local de las notas | `rincon.bloc.v1` |
| Copia local de cada imagen | `bloc.media.*`, una clave por imagen (en web vive en IndexedDB vía `lib/local_vault.dart`) |

## Recibir

- Una sola escucha en vivo por espacio. Los datos de las notas llegan primero y cada foto se suma apenas baja.
- `hasImage` evita bajar una foto cuya ruta ya está en el teléfono. Cada versión tiene otra ruta, así que una foto cambiada sí se baja.
- Si una descarga falla, la espera entre reintentos crece de 12 segundos a unos 5 minutos. Una foto que ya no existe en Storage no se reintenta sola: la tarjeta ofrece «Reintentar».
- Recibir notas solo reescribe el mural, no monedas ni cartas.

## Enviar

- Los cambios quedan en `_dirtyNotes` y se envían por campos, para no pisar lo que editó la otra persona.
- Sin red quedan pendientes. El encabezado muestra cuántos faltan.
- Cambiar un dibujo borra su `mediaPath`: se sube como imagen nueva sin bajar la anterior.

## Autoría y color

- Cada nota lleva `editor` (cuenta que la cambió), `updatedAt` y `colorIndex`. Las antiguas no los traen: se ven sin firma y toman un color por su orden.
- El color queda guardado, así que borrar una nota no cambia el de las demás.
- El encabezado muestra cuántas personas hay conectadas (`Backend.presenceStatus`). En pantallas chicas quedan los gatos y el número.
- Tocar un texto largo abre la nota completa.

## Cartas pegadas

`lib/bloc_stickers.dart` pega una carta de la Colección con su foil. Viaja como referencia dentro de `mediaKind`, sin subir una imagen. Una versión anterior de la app no sabe dibujarla. `KeepMemoryButton` guarda un salto de Ascenso o una celestial en el bloc.

## Guardar un momento

`GameStore.keepMoment(texto)` pega una nota desde el resultado de un juego, una carta o un premio. Pásalo como `onKeep` a `GameResultCard` y aparece `KeepMemoryButton`. Úsalo solo en resultados que valga la pena recordar: una victoria o un récord.

## Espacio y dibujo

- Al guardar el mural se borran del dispositivo las imágenes que ninguna nota usa, conservando solo las referenciadas por copias de recuperación (`rincon.bloc.v1.recovery`) o cuentas archivadas (`firebase.account.*`). En Storage, las versiones antiguas permanecen: las reglas no permiten borrarlas desde la app.
- El pintor (`lib/bloc_drawing.dart`) ofrece muestras de color de 48 × 48 con nombres accesibles en español y pide confirmación antes de descartar un dibujo con trazos sin guardar.

## Búsqueda de jugadores

`lib/bloc_people.dart` expone `PeopleSearch`: consulta `user_directory` una sola vez por texto tras una pausa al escribir, conserva los resultados anteriores mientras llega la búsqueda nueva y evita repetir lecturas al redibujar. Se comparte entre Nuestro bloc, intercambios de cartas y las invitaciones de Bomber Miau.

## Probar

`test/note_photos_test.dart`, `test/note_sync_test.dart`, `test/bloc_board_test.dart`, `test/bloc_couple_test.dart`, `test/people_search_test.dart` y `test/ui_wave_one_test.dart` no usan red. La subida y la descarga reales se prueban contra emuladores; ver [guardado-y-nube.md](guardado-y-nube.md#probar-contra-emuladores).
