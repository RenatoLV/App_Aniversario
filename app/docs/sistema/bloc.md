# Nuestro bloc

`lib/bloc_board.dart` dibuja el mural, `lib/store.dart` lo guarda en el teléfono y `lib/backend.dart` habla con Firebase.

| Dato | Dónde queda |
| --- | --- |
| Texto, posición y tamaño | Firestore, `spaces/{espacio}/notes/{nota}` |
| Fotos y dibujos | Storage, `spaces/{espacio}/notes/{nota}/{versión}` |
| Copia local de las notas | `rincon.bloc.v1` |
| Copia local de cada imagen | `bloc.media.*`, una clave por imagen |

## Recibir

- Una sola escucha en vivo por espacio. Los datos de las notas llegan primero y cada foto se suma apenas baja.
- `hasImage` evita bajar una foto cuya ruta ya está en el teléfono. Cada versión tiene otra ruta, así que una foto cambiada sí se baja.
- Si una descarga falla, la espera entre reintentos crece de 12 segundos a unos 5 minutos. Una foto que ya no existe en Storage no se reintenta sola: la tarjeta ofrece «Reintentar».
- Recibir notas solo reescribe el mural, no monedas ni cartas.

## Enviar

- Los cambios quedan en `_dirtyNotes` y se envían por campos, para no pisar lo que editó la otra persona.
- Sin red quedan pendientes. El encabezado muestra cuántos faltan.
- Cambiar un dibujo borra su `mediaPath`: se sube como imagen nueva sin bajar la anterior.

## Espacio

Al guardar el mural se borran del teléfono las imágenes que ninguna nota usa, salvo que exista una copia de recuperación (`rincon.bloc.v1.recovery`). En Storage, las versiones antiguas permanecen: las reglas no permiten borrarlas desde la app.

## Búsqueda de jugadores

`lib/bloc_people.dart` expone `PeopleSearch`: consulta `user_directory` una sola vez por texto tras una pausa al escribir, conserva los resultados anteriores mientras llega la búsqueda nueva y evita repetir lecturas al redibujar. Se comparte entre Nuestro bloc, intercambios de cartas y las invitaciones de Bomber Miau.

## Probar

`test/note_photos_test.dart`, `test/note_sync_test.dart`, `test/bloc_board_test.dart` y `test/people_search_test.dart` no usan red. La subida y la descarga reales se prueban contra emuladores; ver [guardado-y-nube.md](guardado-y-nube.md#probar-contra-emuladores).
