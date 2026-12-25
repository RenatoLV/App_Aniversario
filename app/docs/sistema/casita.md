# La casita

La sala de Inicio y los cuartos de cuidado son la misma casa: comparten decoración, luz del día y estado de los gatos.

| Archivo | Contenido |
| --- | --- |
| `lib/cat_room.dart` | Sala: ventana, cuadro, rincón, puerta al patio y gatos |
| `lib/cat_care_screen.dart` | Pestañas Sala, Comida, Baño, Ropa y Dormitorio, y el modo decorar |
| `lib/house_decor.dart` | Qué se puede cambiar en cada cuarto (`roomSlots`) y los valores por defecto (`RoomDecor`) |
| `lib/house_decor_art.dart` | Dibujo de alfombras, asientos, rincones y pared. Escena y miniaturas usan el mismo dibujo |
| `lib/house_decor_tray.dart` | Panel inferior y botones sobre la escena |
| `lib/patio_art.dart` | Puerta al patio (`PatioDoorPainter`) |

## Decorar

- Se entra con la brocha de Inicio o con «Decorar» dentro de cualquier cuarto. Cada cambio se ve y se guarda al instante.
- Se elige desde el panel o tocando el objeto en la escena.
- La puerta no se puede quitar: es la entrada al patio. Sí toma el color de la sala.
- El dormitorio es de cada gato. Los demás cuartos son compartidos.

## Guardado

`catCare.house` guarda solo los cuartos cambiados, dentro de `rincon.v1`, y viaja con el progreso. Un guardado anterior no trae esa clave y conserva el aspecto original. Un valor desconocido vuelve al de fábrica. Una versión de la app anterior a este cambio la descarta al guardar.

## Agregar una opción

1. Suma su id en `house_decor.dart`.
2. Dibújala en `house_decor_art.dart`; la miniatura sale sola.
3. Prueba con `test/house_decor_test.dart`, que cubre 320 × 640 con texto al 200 %.

## Toques

No envuelvas la sala con `onDoubleTap`: retrasa 300 ms todos los botones que contiene. El doble toque se detecta con un `Listener`, que no compite por el gesto.
