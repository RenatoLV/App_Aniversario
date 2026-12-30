# APK y actualizaciones

GitHub Releases distribuye APK Android ARM64 firmadas siempre con la misma clave. La app comprueba la última versión estable al abrir el menú; el botón de actualizaciones permite descargarla. Android solicita confirmar la instalación. No requiere Firebase para descargar actualizaciones.

Para publicar cambios:

1. Confirma y sube cambios de `app/` a `main`. Puedes cambiar el nombre de versión en `app/pubspec.yaml`, por ejemplo `1.1.2+4`.
2. GitHub Actions asigna un número de compilación creciente (1000 + número de ejecución), prueba y compila el commit, firma la APK y publica APK, `update.json` y checksum en Releases. La etiqueta se crea automáticamente, por ejemplo `v1.1.2-build1004`.
   Además crea parches desde las cinco versiones anteriores para que la app descargue solo los cambios. Uncanny Cat Golf no va en la APK: se descarga una vez desde la release fija `uncanny-original-1.0.3b-mobile1`, que no hay que borrar. Detalle en `app/docs/sistema/pruebas-y-actualizaciones.md`.
   Las pruebas de la app, las del servidor, las nativas y la compilación corren a la vez; `publicar` espera a las cuatro y no crea nada si una falla.
3. También se puede ejecutar **Android release** manualmente desde Actions. Cada ejecución nueva genera una versión instalable más reciente; repetir una misma ejecución mantiene su número.

No reinicies el contador de este workflow ni publiques después una APK local con un número inferior al último publicado. Para compilación local posterior usa `--build-number` con un número mayor y pasa ese mismo valor mediante `ANDROID_BUILD_NUMBER` a `prepare_release.cjs`.

Los secretos `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS` y `ANDROID_KEY_PASSWORD` ya están configurados con la clave actual, con autorización expresa del propietario. Nunca publiques ni reemplaces esa clave: Android solo permite actualizar sobre una APK con la misma firma. Guarda una copia privada de seguridad. En compilaciones locales se utiliza la clave actual de `~/.android/debug.keystore`; CI exige los secretos de firma y nunca genera una clave alternativa.

Esta distribución conserva la firma de la APK 1.1.0 creada en este equipo. Instalaciones antiguas con otra firma requieren migrar por separado. No desinstales una instalación antigua sin respaldar los datos.

Firebase Android (proyecto `cumplemes`) ya tiene los SHA-1 y SHA-256 de esta firma; `google-services.json` se actualizó para el acceso Google. El acceso real debe comprobarse también en el teléfono con una cuenta del usuario.

## Versión web (GitHub Pages)

Además de la APK en Releases y los scripts locales de PC (`probar-en-pc.ps1` y `abrir-web.ps1`), el juego se publica en GitHub Pages:

`https://renatolv.github.io/App_Aniversario/`

1. Cada push de `app/` a `main` (excepto docs y `.md`) ejecuta `.github/workflows/web-pages.yml` en paralelo a **Android release**.
2. El workflow valida con `flutter analyze` y `flutter test` mientras compila `flutter build web --release --no-wasm-dry-run --base-href "/App_Aniversario/"`, borra `build/web/canvaskit` (se sirve desde gstatic.com), añade `.nojekyll` y `404.html` y publica solo si todo pasó, mediante GitHub Actions sin modificar el `build-number` de Android.
3. También se puede ejecutar **Web release (GitHub Pages)** manualmente desde Actions con `workflow_dispatch`.

### Configuración única antes de la primera publicación web

1. En el repositorio de GitHub: **Settings → Pages → Build and deployment → Source**, elegir **GitHub Actions**.
2. En Firebase Console (`cumplemes`) → **Authentication → Settings → Authorized domains**, agregar `renatolv.github.io`.
3. Actualizar el CORS del bucket de Storage para incluir `https://renatolv.github.io` (requerido por fotos y dibujos de Nuestro bloc):
   ```powershell
   node app/tool/firebase_admin_check.cjs --storage-cors --fix-cors
   ```
4. Si una versión cambia reglas (`firestore.rules`, `storage.rules`, `database.rules.json`) o `app/functions/`, desplegar **antes** de publicar la APK o la web (desde `app/`):
   ```powershell
   firebase deploy --only "firestore,storage,database,functions" --project cumplemes
   ```

En la versión web funcionan todos los juegos Flutter, La casita, Sobres, Colección, Nuestro bloc, rankings globales y Bomber Miau en línea. Uncanny Cat Golf, la cámara 3D, la vibración, la inclinación física y el actualizador de APK siguen siendo exclusivos de la APK Android.
