# La casita

La sala de Inicio y los cuartos de cuidado son la misma casa: comparten decoración, luz del día y estado de los gatos.

| Archivo | Contenido |
| --- | --- |
| `lib/cat_room.dart` | Sala: ventana, cuadro, rincón, puerta al patio y gatos |
| `lib/cat_mover.dart` | Tomar a un gato y soltarlo: caída, rebote e inercia en sala, patio y dormitorio |
| `lib/cat_care_screen.dart` | Pestañas Sala, Comida, Baño, Ropa y Dormitorio, y el modo decorar |
| `lib/house_decor.dart` | Qué se puede cambiar en cada cuarto (`roomSlots`) y los valores por defecto (`RoomDecor`) |
| `lib/house_items.dart` | Catálogo de 78 objetos sueltos (`houseItems`), su posición y sus límites (`HouseItem`) |
| `lib/house_items_art.dart` | Dibujo de cada objeto; la miniatura usa el mismo |
| `lib/house_items_layer.dart` | Mover, agrandar, girar, duplicar y quitar objetos |
| `lib/house_decor_art.dart` | Dibujo de alfombras, asientos, rincones y pared. Escena y miniaturas usan el mismo dibujo |
| `lib/house_decor_tray.dart` | Panel inferior y botones sobre la escena |
| `lib/sleeping_cat_notice.dart` | Aviso y botón «Despertar a Maru/Lady» cuando la luz del dormitorio está apagada |
| `lib/christmas_season.dart` | `isChristmasSeason`: limita guirnaldas y nieve navideña a diciembre |
| `lib/patio_art.dart` | Puerta al patio (`PatioDoorPainter`) |
| `lib/patio_garden.dart` | Pelotita, mariposas o luciérnagas y hierba gatera del patio |

## Decorar y cuidado

- Se entra con la brocha de Inicio o con «Decorar» dentro de cualquier cuarto. Cada cambio se ve y se guarda al instante.
- El botón «Cuidar» abre Comida, o Baño si la limpieza es más urgente. Si un gato duerme con la luz apagada, aparece `SleepingCatNotice` para despertarlo (entrar al Patio ya no enciende las luces en silencio).
- En el ropero, la pestaña «Cara» agrupa lentes y accesorios faciales (conservando `ClothingSlot.eyes` por compatibilidad de guardado y Bomber). «Comprar y aplicar» muestra total y pide confirmación; cualquier error se muestra junto al botón.
- Se elige desde el panel o tocando el objeto en la escena.
- La puerta no se puede quitar: es la entrada al patio. Sí toma el color de la sala.
- Dormir solo existe en la casa: `CatActor` usa la luz del dormitorio con `respectRest: true` (sala y cuartos, salvo el ropero). En los juegos los gatos siempre están despiertos. Dormido no camina, no come ni se baña hasta despertarlo.
- El dormitorio es de cada gato. Los demás cuartos son compartidos. Quien eligió el arbolito de Navidad lo conserva todo el año; sin decoración guardada, fuera de diciembre aparece una planta.

- «¡Combinar a ambos!» viste al otro gato con las prendas equipadas que ya son tuyas y permite deshacer.
- En salas de menos de 300 px, Lady espera al lado de la puerta para no taparla.

## Tomar a los gatos

Se mantiene presionado y se arrastra. Al soltarlo, `CatFall` lo hace caer con el impulso del dedo: rebota, frena en el piso y no sale de la escena. El gato siempre termina en su línea de piso; solo cambia de lugar hacia los lados. Con las animaciones reducidas queda en el piso de inmediato. Un gato dormido con la luz apagada no se puede tomar.

`CatMover` va como lo más externo de su lugar en el `Stack`. Si lo envuelve algo que revisa sus propios bordes (`RepaintBoundary`, `Opacity`), no se podría volver a tomar donde cayó.

## Objetos sueltos

- Cada cuarto admite hasta 24 (`HouseItem.perRoom`). Se arrastran dentro de la escena, también con las flechas del panel, y cambian de tamaño entre 0,6 y 1,7.
- `HouseItem.inside` manda: los muebles se quedan en el piso, los cuadros en la pared y nada sale de la escena. Pasa por ahí todo lo que se carga o se mueve.
- El orden de la lista es el orden de dibujo: el último queda adelante.
- El cuadro y el rincón también se mueven; su distancia al lugar original va en `moved`.
- Los del grupo Lucky Palace se ven en el panel, pero solo se colocan después de ganarlos (`CatCare.unlockDecor`), uno de cada uno.

## Clima

`PatioWeather` parte al abrir Inicio. La misma ventana (`WindowLandscape`) se ve en la sala, la cocina y el dormitorio.

## Patio

Los juegos se abren solo desde los botones de la escena, que se dibujan al final para que ningún gato ni mariposa los tape. La hierba gatera se riega una vez al día y se cosecha al tercer riego, sin perderse si pasan días (`catnip` en `rincon.v1`). Con lluvia o tormenta los gatos despiertos abren paraguas (`RainUmbrella`). Las mariposas no salen con lluvia, nieve ni niebla.

## Guardado

`catCare.house` guarda solo los cuartos cambiados, dentro de `rincon.v1`, y viaja con el progreso. Un guardado anterior no trae esa clave y conserva el aspecto original. Un valor desconocido vuelve al de fábrica. Los objetos van en `items`, los movimientos en `moved` y los fondos en `paper` y `floor`; posiciones como fracción de la escena, para que calcen en cualquier pantalla. `catCare.ownedDecor` guarda los ganados en el casino. Una versión de la app anterior a este cambio la descarta al guardar.

## Agregar una opción

1. Suma su id en `house_decor.dart`.
2. Dibújala en `house_decor_art.dart`; la miniatura sale sola.
3. Prueba con `test/house_decor_test.dart`, que cubre 320 × 640 con texto al 200 %.

Para un objeto suelto: súmalo a `houseItems`, dibújalo en `house_items_art.dart` y corre `test/house_items_test.dart`. Los IDs quedan guardados: agrega, nunca renombres.

## Toques

No envuelvas la sala con `onDoubleTap`: retrasa 300 ms todos los botones que contiene. El doble toque se detecta con un `Listener` que ignora toques sobre los gatos, la ventana y el encabezado para no interrumpir caricias ni cambios de paisaje.
