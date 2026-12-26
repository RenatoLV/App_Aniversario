# Anivermaru

Aplicación Flutter de aniversario con minijuegos, Maru y Lady animados, casita decorable, sobres holográficos con escenas celestiales, colección de cartas y bloc compartido. El mismo proyecto corre en **web (GitHub Pages y PC)** y **Android (APK en GitHub Releases)**.

- **Jugar en la web (GitHub Pages):** `https://renatolv.github.io/App_Aniversario/` *(publicado automáticamente con `.github/workflows/web-pages.yml`; detalle en [RELEASES.md](RELEASES.md))*
- **APK Android y actualizaciones livianas por parche:** GitHub Releases (`.github/workflows/android-release.yml`, detalle en [RELEASES.md](RELEASES.md))
- **Documentación del sistema (vigente):** [app/docs/sistema/README.md](app/docs/sistema/README.md)
- **Configuración de Firebase:** [app/FIREBASE.md](app/FIREBASE.md)

El backend activo es **Firebase**. Android y web conservan datos locales sin internet y sincronizan al recuperar conexión. El álbum cuenta **422 cartas obtenibles** entre memes y celestiales animadas (las seis cartas de ejemplo antiguas solo se muestran si ya las tenías). Las celestiales aparecen en los sobres Momazos vol. 1 y vol. 2 con probabilidad de 1 % por apertura. Los sobres normales empiezan en 20 monedas y suben 5 por apertura hasta un máximo de 70 (reinicio diario local); el sobre celestial cuesta 5.000 monedas. Para añadir GIF: [app/CELESTIAL_CARDS.md](app/CELESTIAL_CARDS.md).

## Qué incluye

- **Miau Invaders:** juego espacial por oleadas de 5 niveles con jefes, arte por mundos, piloto Maru o Lady (con su ropa de la casita), modo Dúo (`2×`), mejoras de disparo, Zarpazo, rachas y modo sin fin tras completar la campaña. Detalles: [app/docs/sistema/miau-invaders.md](app/docs/sistema/miau-invaders.md).
- **Fútbol de patitas:** penales en el patio con tiros con efecto, arquero que recuerda los últimos tiros y rachas en clasificación global.
- **Bomber Miau:** arena 11 × 13 en cuatro mapas, Maru, Lady, Milo y Nube (con el modelo compartido de la casita), seis poderes, IA sin conexión en tres niveles (Fácil, Normal y Difícil), palanca flotante o flechas fijas con modo zurdo, y duelos en línea vía Firebase con invitaciones. Detalles: [app/BOMBER_MIAU.md](app/BOMBER_MIAU.md), [app/docs/sistema/bomber-miau.md](app/docs/sistema/bomber-miau.md) y [app/docs/sistema/tiempo-real.md](app/docs/sistema/tiempo-real.md).
- **La casita decorable:** Sala, Comida, Baño, Ropa y Dormitorio independientes por gato; modo **Decorar** (colores, ventanas, paredes, cojines, rincones, alfombras y 78 objetos que se mueven a gusto), refri animado, baño táctil y 40 prendas iniciales compartidas con los juegos y sobres. Detalles: [app/CAT_CARE.md](app/CAT_CARE.md) y [app/docs/sistema/casita.md](app/docs/sistema/casita.md).
- **Sobres, carta obtenida y escenas celestiales:** veintiún estilos de apertura para sobres individuales (siete compartidos, siete de Maru y siete de Lady), siete para lotes de diez con mazo y mesa interactiva, siete escenas celestiales con efectos de sonido propios y relieves foil plateado y dorado en apertura y colección. Detalles: [app/docs/sistema/sobres.md](app/docs/sistema/sobres.md).
- **Lucky Palace y Patita de la Suerte:** tragamonedas, raspes, ruleta diaria gratuita y mostrador de **Premios** (monedas, seis prendas y dos objetos para la casita, canjeables una vez) con saldo local de fichas separado de las monedas y cuatro canciones compartidas. Detalles: [app/docs/sistema/lucky-palace.md](app/docs/sistema/lucky-palace.md).
- **Celebración cada día 21 y temporada navideña:** «¡Feliz maruversario!», torta de dos pisos y seis animaciones rotativas (una vez por sesión, respetando reducir animaciones); las guirnaldas y nieve navideñas aparecen automáticamente en diciembre.
- **Marus vs Zombies:** campaña de seis mundos y 60 misiones, once gatos defensores, Roombas, poderes humanos, desafíos y supervivencia. Detalles: [app/MARUS_VS_ZOMBIES.md](app/MARUS_VS_ZOMBIES.md).
- **Ascenso Maruzon:** saltos verticales infinitos con ocho zonas hasta el espacio, monedas, cohetes e inclinación opcional en Android. Detalles: [app/GALACTIC_LEAP.md](app/GALACTIC_LEAP.md).
- **Candy Churu Cat:** tablero 9 × 9 con 20 niveles progresivos, cinco tipos de objetivo, pistas, especiales y guardado liviano. Detalles: [app/MATCH3.md](app/MATCH3.md) y [app/docs/sistema/candy-churu-cat.md](app/docs/sistema/candy-churu-cat.md).
- **Wordlady:** Wordle de cinco letras en español y chilenismos con 100 monedas por victoria y dos pistas diarias. Diccionarios Hunspell de https://github.com/wooorm/dictionaries (proyecto RLA-ES de Santiago Bosio, MPL 1.1+; licencia en `app/assets/wordle_dictionary_license.txt`).
- **Block Blaster Maru Editions:** tablero 8 × 8 con combos, patitas que barren líneas, saltos de Maru y Lady desde tres líneas, paletas por puntaje, récord y monedas. Detalles: [app/docs/sistema/block-blaster.md](app/docs/sistema/block-blaster.md).
- **Música rotativa:** cambia al abrir la app y entre juegos sin repetir la última canción. Detalles: [app/docs/sistema/musica.md](app/docs/sistema/musica.md).
- **Colección, Nuestro bloc y rankings globales:** álbum por volumen con variantes foil, intercambios de cartas, mural compartido con notas, fotos y dibujos editables ([app/docs/sistema/bloc.md](app/docs/sistema/bloc.md)), búsqueda de jugadores (`PeopleSearch`) y clasificaciones globales en ocho juegos ([app/docs/sistema/guardado-y-nube.md](app/docs/sistema/guardado-y-nube.md)).
- **Exclusivo de Android:** Uncanny Cat Golf (Godot 4.4.1, descarga opcional de 528 MB), cámara 3D para cartas, inclinación/vibración y actualizador in-app con parches livianos (`.patch`).

## Requisitos

- [Flutter](https://docs.flutter.dev/get-started/install) estable, disponible en `PATH`.
- Chrome o Edge para ejecutar la versión web.
- Android Studio y un SDK de Android para compilar o ejecutar en un teléfono/emulador.
- Python 3 y Pillow solamente si se quieren importar memes nuevos.

Comprueba la instalación:

```powershell
flutter doctor
```

## Instalación

```powershell
git clone https://github.com/RenatoLV/App_Aniversario.git
cd App_Aniversario\app
flutter pub get
```

La aplicación funciona sin internet. Los cambios se guardan localmente; con una cuenta Google se sincronizan después con Firebase.

### Ejecutar o probar en web (PC y GitHub Pages)

- **Versión publicada en navegador:** `https://renatolv.github.io/App_Aniversario/` (actualizada automáticamente por `.github/workflows/web-pages.yml`).
- **Prueba local en PC (sin Firebase, con marco de teléfono/tablet):** desde la raíz del repositorio:

```powershell
powershell -ExecutionPolicy Bypass -File .\probar-en-pc.ps1
```

- **Prueba local en PC (conectada a Firebase en puerto 7360):**

```powershell
powershell -ExecutionPolicy Bypass -File .\abrir-web.ps1
```

- **Desarrollo directo con Flutter** (desde `app/`):

```powershell
flutter run -d chrome
```

### Ejecutar o compilar para Android

Con un teléfono con depuración USB o un emulador disponible:

```powershell
flutter devices
flutter run
```

Para generar una APK de prueba:

```powershell
flutter build apk --debug
```

El archivo queda en `app/build/app/outputs/flutter-apk/app-debug.apk`.

## Configuración de Firebase

Consulta [app/FIREBASE.md](app/FIREBASE.md) para configurar el backend activo.

## Memes y cartas

Las imágenes listas para usar están en `app/assets/memes/`. El orden estable de las cartas se guarda en `app/tool/meme_catalog.json` y el código generado en `app/lib/meme_cards.dart`.

Para añadir imágenes nuevas:

1. Copia archivos JPG, JPEG, PNG o WebP a una carpeta. También se reconocen imágenes válidas sin extensión.
2. Instala Pillow una sola vez:

   ```powershell
   py -m pip install Pillow
   ```

3. Desde la raíz del repositorio ejecuta:

   ```powershell
   py app/tool/import_memes.py --source "C:\ruta\a\tus\memes"
   ```

4. Revisa `app/tool/meme_contact_sheet.jpg` y vuelve a ejecutar o compilar Flutter.

El importador convierte las imágenes a WebP, evita nombres duplicados y añade las cartas al final del catálogo. Nunca reordena los IDs existentes, por lo que una colección guardada sigue apuntando a las mismas cartas. El nombre del archivo se usa como nombre de la carta.

## Validación

### Uncanny Cat Golf

Integración Android del juego original con Godot 4.4.1, sus assets y mapas completos y controles táctiles en vertical. Juego original de **SH2K (SlappyHappy2000) y The Canny Crew**: [Uncanny Cat Golf en itch.io](https://slappyhappy2000.itch.io/uncanny-cat-golf). Créditos completos y diferencias frente al proyecto original en [la auditoría](app/docs/uncanny-audit.md); [notas de la versión 1.11.0](app/docs/release-1.11.0.md).

Desde `app`:

```powershell
flutter analyze
flutter test
```

## Estructura

- `app/`: aplicación Flutter, assets y herramientas de importación.
- `memes/por_agregar/`: instrucciones para preparar futuros lotes de imágenes.

## Datos y seguridad

Firebase protege datos por UID y membresía del mural; los rankings son comunes a usuarios autenticados. Monedas, cartas, partidas y notas tienen guardado local y sincronización posterior. Los conflictos entre dispositivos conservan ambas versiones para elegir. Antes de distribuir: firma release estable, validación física de cámara/inclinación, App Check y validación de puntuaciones/recompensas en servidor. No subir credenciales privadas ni claves de firma.
