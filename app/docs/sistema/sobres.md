# Apertura de sobres

La animación solo presenta el resultado: no cambia precios ni probabilidades (están en [economia.md](economia.md)).

## Archivos

| Archivo | Contenido |
| --- | --- |
| `lib/pack_styles.dart` | Movimientos y momentos de sonido |
| `lib/card_reveal_art.dart` | Carta obtenida: luz por rareza, cinta, marco metálico y fila de diez |
| `lib/card_foil.dart` | Relieve de los foils, en la carta obtenida y en la colección |
| `lib/pack_props.dart` | Objetos que usa el gato: lana, cuerda, varita, tijeras, globo, caña, espejo… |
| `lib/opening_bag.dart` | Elección sin repetir, compartida con la música |
| `lib/pack_opening.dart` | Dibujo del sobre, las cintas, el gato y los diez sobres |
| `lib/pack_summary.dart` | Resumen de las diez cartas y barra de legendaria asegurada |
| `lib/ten_pack_table.dart` | Las diez cartas boca abajo y el aviso de una celestial |
| `lib/celestial_scenes.dart` | Las siete escenas celestiales |
| `lib/celestial_reveal.dart` | Pantalla de la carta celestial, con textos, sonidos y botones |
| `tool/create_pack_sfx.py` | Genera los sonidos `pack_*` y `celestial_*` |

## Orden de una compra

1. `_openPack` elige la apertura y corre la animación: 3,1 s un sobre, 3,9 s el lote.
2. Al terminar, o al tocar «Revelar ahora», se cobra y se sortea. Si la app se cierra antes, no se cobra.
3. En el lote aparece la mesa: 2,2 s, o 4,4 s si hay una celestial. El sorteo ya está guardado.
4. Las cartas se muestran una por una. Las celestiales usan su escena de 5,2 s; la carta llega en `celestialImpact`.
5. «Saltar repetidas» muestra solo las nuevas que faltan (`newVariants`: una rareza o un foil que no tenías también es nuevo), más cualquier legendaria o superior. Tocar fuera de la carta, Espacio o Enter pasan a la siguiente.
6. El resumen permite abrir otros diez y mirar cada carta.

Con las animaciones reducidas se salta todo y la carta aparece de inmediato.

## Variantes

- **Un sobre** (`PackStyle`), los dos gatos: tirón de la cinta, mordida, zarpazo, salto encima, sacudida, tijeras y globo.
- **Solo Maru:** cabezazo, bola de lana, cuerda, escarbar, estornudo, caña de pescar y patineta.
- **Solo Lady:** varita mágica, beso, baile con cinta, lazo, sombrilla, canción y espejo.
- **Lote** (`MultiPackStyle`): lluvia, abanico, torre, rueda, caja de regalo, tren y malabares.
- **Celestial** (`CelestialScene`): eclipse, cometa, gato de estrellas, portal, puertas del cielo, aurora y reloj.

Cada gato tiene su propia ronda de catorce. Todas salen una vez antes de repetirse, y nunca dos veces seguidas. `OpeningBag` guarda la ronda en el teléfono (`packs.styles.*`), así que sigue al reabrir la app; las celestiales la reinician.

## Agregar una

- **Un sobre:** suma el valor a `PackStyle` con sus sonidos en orden (y `cat` si es de uno solo), su caso en `PackPose.at` y, si usa un objeto, su dibujo en `paintPackProp`. El gato no puede avanzar más de 26 unidades por cuadro; lo revisa `test/pack_styles_test.dart`.
- **Lote:** suma el valor a `MultiPackStyle`, la posición en `MiniPack.pose` y los gatos en `_MultiPackPainter`.
- **Celestial:** suma el valor a `CelestialScene`, su dibujo en `CelestialScenePainter` y la llegada de la carta en `_arrival`.

Las patas se dibujan aparte con `paintCatForeleg`, sobre el punto que sostienen. Cerca del cuerpo se ve solo la pata.

## Carta obtenida

- Cada rareza suma algo a la escena: halo y patitas, rayos desde poco común, doble corona desde épica, confeti desde legendaria. La mítica tiene marco arcoíris.
- La foil plateada refleja facetas de hielo; la dorada lleva patitas en relieve. Ambas se suavizan al centro para no tapar la imagen. La colección y las cartas celestiales (`CelestialRevealDialog`) también muestran el relieve foil y el sello «NUEVA».
- `cardPrintColors` en `lib/card_reveal_art.dart` oscurece la paleta de cada carta para mantener contraste legible sobre cualquier imagen; lo reutilizan Colección y el visor 3D.
- De a diez, los sobres terminan en un mazo (`MiniPack.deck`) y la mesa reparte desde ahí. Al tocar Siguiente, la carta vista sale volando y entra la próxima (`_CardPass`).
- Los pesos de `Fredoka` y `Nunito` se compilan como fuentes estáticas en `pubspec.yaml` (`tool/instance_fonts.py`), así que `FontWeight` funciona de forma uniforme en esta pantalla y en toda la app.
