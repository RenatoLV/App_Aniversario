# Agregar un juego

1. **Lógica aparte del dibujo.** Pon las reglas en una clase sin widgets, para poder probarla.
2. **Catálogo.** Agrega una `HomeGameEntry` en `lib/home_catalog.dart`, con su `HomeGameArtKind`, y dibuja su portada.
3. **Lanzamiento.** Agrega el caso en `_launchGame` de `lib/home.dart` y la ruta en la transición de colores.
4. **Música.** Registra la escena en `lib/game_audio.dart` y en `assets/audio/music/tracks.json`.
5. **Guardado.** Sigue [guardado-y-nube.md](guardado-y-nube.md). Guarda también al salir y al pasar a segundo plano, no solo al terminar.
6. **Premios.** Elige el método de pago en la tabla de recibos y anota el monto en [economia.md](economia.md).
7. **Piezas comunes.** Usa la moneda, la pausa, el selector de gato y las teclas de [componentes-compartidos.md](componentes-compartidos.md).
8. **Ranking, si corresponde.** Requiere cambiar las reglas de Firestore: avisa antes.

## Antes de darlo por terminado

- Se ve bien en 320 × 640 con texto al 200 % y en 390 × 844 con texto normal.
- Los objetivos táctiles miden al menos 48 × 48 y los iconos tienen nombre accesible.
- Respeta `MediaQuery.disableAnimationsOf`.
- Pausa al pasar a segundo plano y no pierde el récord al salir.
- `flutter analyze` sin avisos y la suite completa aprobada.
- Probado en un teléfono: las pruebas no miden fluidez, sonido ni vibración.
