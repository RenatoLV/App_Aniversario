# Pruebas en el computador y actualizaciones

## Probar en el computador

Desde la raíz del repositorio:

```powershell
powershell -ExecutionPolicy Bypass -File .\probar-en-pc.ps1
```

Compila el código actual (cerca de 1 minuto) y abre `http://127.0.0.1:7361/telefono.html`, con botones para cambiar entre teléfono, teléfono chico y tablet. Repite el comando después de cada cambio y toca **Recargar**.

- Solo se ve en este computador. No publica nada.
- Compila con `ANIVERMARU_LOCAL_PREVIEW=true`: no conecta con Firebase. El progreso de prueba vive en el navegador, separado del real.
- `abrir-web.ps1` es distinto: usa el puerto 7360 y sí conecta con Firebase.
- Solo en Android: Uncanny Cat Golf, cámara de cartas, vibración, inclinación y el actualizador. La fluidez del teléfono tampoco se puede juzgar aquí.

## Pantallas y rendimiento

Reglas para que una pantalla vaya fluida a 120 Hz (8,3 ms por cuadro) y no gaste batería:

- Un dibujo que se repite entre cuadros va en `SpriteCache` (`lib/sprite_cache.dart`): se pinta una vez a la resolución real y luego se copia. Llama a `begin` por cuadro y a `clear` al cerrar.
- Un texto dentro de un `CustomPainter` va en `textCache` (`lib/text_cache.dart`), nunca en un `TextPainter` nuevo.
- Nada de `MaskFilter.blur` ni `saveLayer` en cada cuadro: dos formas translúcidas se ven igual.
- El tiempo se acumula en `double`. Redondear cada cuadro atrasaba Bomber un 4 % a 120 Hz.
- Si el juego avanza a pasos de 1/60 s, no proceses ni pintes los cuadros donde no avanzó.
- Las monedas de una partida se abonan juntas (cada 5 s, al pausar y al salir): cada abono escribe la partida guardada completa. Al salir se abonan con `scheduleMicrotask`, porque Inicio no puede reconstruirse mientras se cierra la pantalla.
- Un `Ticker` o sensor sin nada que mover se apaga. Un `Timer` periódico pregunta antes por `appOnScreen` (`lib/app_state.dart`).
- Al abrir la app solo se lee lo que Inicio muestra. El saldo del casino y la ruleta salen de `LuckyMirror`, una copia en las preferencias; la base del casino se abre al entrar.

`test/wave_six_test.dart` comprueba estas reglas. Los cuadros por segundo reales se miden en el teléfono con `flutter run --profile`.


- `test/large_text_test.dart` y `test/ui_wave_one_test.dart` revisan 320 × 640 con texto al 200 % y 390 × 844 normal. Agrega ahí cada pantalla nueva.
- Las fuentes `Fredoka` y `Nunito` se empaquetan como pesos estáticos en `assets/fonts/` (los originales variables quedan en `tool/fonts/` y se regeneran con `tool/instance_fonts.py`; en pruebas se cargan vía `test/app_fonts.dart`).
- Un juego en pausa debe silenciar su reloj (`ticker.muted`) y olvidar el último instante: el reloj sigue contando y al volver daría un salto.
- En un dibujo que corre en cada cuadro, usa `textCache` (`lib/text_cache.dart`) para los textos.
- Si corres varios `flutter test` a la vez después de cambiar `pubspec.yaml`, lanza uno primero: chocan al preparar los recursos.

## Publicación web en GitHub Pages

Además de la APK de Android y las pruebas locales en PC, el repositorio publica la versión web en:

`https://renatolv.github.io/App_Aniversario/`

- El flujo `.github/workflows/web-pages.yml` corre en cada push a `main` que toque `app/**` (excluyendo docs y `.md`) o manualmente desde Actions con `workflow_dispatch`.
- Antes de compilar corre `flutter analyze` y toda la suite: si algo falla, no publica. Después borra `build/web/canvaskit` (unos 25 MB que el navegador baja de gstatic.com).
- Compila con `flutter build web --release --no-wasm-dry-run --base-href "/App_Aniversario/"` (sin `ANIVERMARU_LOCAL_PREVIEW`, así que conecta con Firebase real) y agrega `.nojekyll` y `404.html`.
- No comparte contador ni bloquea a `android-release.yml`: republicar solo la web no sube el `build-number` de Android.
- En el navegador no aparece el actualizador de APK: `web/flutter_bootstrap.js` versiona `main.dart.js` para cargar la versión nueva al recargar.
- Requisitos únicos de infraestructura: activar GitHub Pages con fuente **GitHub Actions**, autorizar `renatolv.github.io` en Firebase Authentication y tener `https://renatolv.github.io` en CORS de Storage (`node tool/firebase_admin_check.cjs --storage-cors --fix-cors`).
- Límites frente a Android: los mismos que en PC (Uncanny Cat Golf, cámara 3D, vibración, inclinación y actualizador de APK son exclusivos de Android).

## Actualización liviana

El APK pesa unos 757 MB, y 554 son el paquete de Uncanny Cat Golf. Entre la 1.12.4 y la 1.13.0 cambiaron 10,8 MB, que comprimidos son 4,4.

1. Al publicar, `tool/update_patch.cjs` compara el APK nuevo con los de las tres versiones anteriores y crea un `.patch` por cada una. Comprueba que cada parche reconstruya el APK exacto.
2. `update.json` agrega `size` y `patches: [{from, file, size}]`. Las versiones antiguas de la app ignoran esos campos.
3. `app_updates.dart` busca un parche para el `versionCode` instalado. Si no hay, ofrece la descarga completa.
4. `AppUpdater.startPatch` descarga el parche y `UpdatePatch.kt` arma el APK con el instalado. Solo lo entrega a Android si su SHA-256 es el publicado; si no, la app ofrece la descarga completa.

El formato del parche está descrito al inicio de `tool/update_patch.cjs`. Si cambia, cambia también `UpdatePatch.kt` y el texto `AVMPATCH1`.

Límites:

- Android instala siempre un APK completo: el teléfono necesita unos 800 MB libres mientras actualiza.
- La primera versión que incluya este actualizador se descarga completa, porque la anterior no sabe usar parches.
- Quien esté más de tres versiones atrás descarga el APK completo.
- Si cambia el paquete de Uncanny Cat Golf, el parche incluye el paquete nuevo entero.

Pruebas: `functions/test/update_patch.test.cjs`, `UpdatePatchTest.kt` y `test/app_updates_test.dart`.
