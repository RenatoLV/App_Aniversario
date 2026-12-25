# Apertura de sobres

La animación solo presenta el resultado: no cambia precios ni probabilidades (están en [economia.md](economia.md)).

## Archivos

| Archivo | Contenido |
| --- | --- |
| `lib/pack_styles.dart` | Movimientos, momentos de sonido y elección sin repetir (`OpeningBag`) |
| `lib/pack_opening.dart` | Dibujo del sobre, las cintas, el gato y los diez sobres |
| `lib/ten_pack_table.dart` | Las diez cartas boca abajo y el aviso de una celestial |
| `lib/celestial_scenes.dart` | Las cinco escenas celestiales |
| `lib/celestial_reveal.dart` | Pantalla de la carta celestial, con textos, sonidos y botones |
| `tool/create_pack_sfx.py` | Genera los sonidos `pack_*` y `celestial_*` |

## Orden de una compra

1. `_openPack` elige la apertura y corre la animación: 3,1 s un sobre, 3,9 s el lote.
2. Al terminar, o al tocar «Revelar ahora», se cobra y se sortea. Si la app se cierra antes, no se cobra.
3. En el lote aparece la mesa: 2,2 s, o 4,4 s si hay una celestial. El sorteo ya está guardado.
4. Las cartas se muestran una por una. Las celestiales usan su escena de 5,2 s; la carta llega en `celestialImpact`.

Con las animaciones reducidas se salta todo y la carta aparece de inmediato.

## Variantes

- **Un sobre** (`PackStyle`): tirón de la cinta, mordida, zarpazo, salto encima y sacudida.
- **Lote** (`MultiPackStyle`): lluvia, abanico, torre, rueda y caja de regalo.
- **Celestial** (`CelestialScene`): eclipse, cometa, gato de estrellas, portal y puertas del cielo.

Todas salen una vez antes de repetirse, y nunca dos veces seguidas. Ese orden no se guarda al cerrar la app.

## Agregar una

- **Un sobre:** suma el valor a `PackStyle` con sus sonidos en orden y su caso en `PackPose.at`. El gato no puede avanzar más de 26 unidades por cuadro; lo revisa `test/pack_styles_test.dart`.
- **Lote:** suma el valor a `MultiPackStyle`, la posición en `MiniPack.pose` y los gatos en `_MultiPackPainter`.
- **Celestial:** suma el valor a `CelestialScene`, su dibujo en `CelestialScenePainter` y la llegada de la carta en `_arrival`.

Las patas se dibujan aparte con `paintCatForeleg`, sobre el punto que sostienen. Cerca del cuerpo se ve solo la pata.
