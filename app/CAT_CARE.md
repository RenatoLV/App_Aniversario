# La casita de Maru y Lady

> Ficha técnica de la decoración compartida y mapa de archivos en [docs/sistema/casita.md](docs/sistema/casita.md).

Toca «Cuidar» o haz doble toque en un espacio libre de la casita de Inicio para entrar (abre Comida, o Baño si es más urgente), o usa el botón de la brocha para abrir directo el modo **Decorar**. Si un gato duerme con la luz apagada, aparece un aviso con botón para despertarlo.
El selector superior cambia entre Maru y Lady; cada uno tiene sus propios cuidados,
su conjunto de ropa y su dormitorio. Las cinco pestañas (**Sala**, **Comida**, **Baño**, **Ropa** y **Dormitorio**) permanecen
visibles al desplazarse y comparten la luz del día y la decoración elegida. Cocina, baño y armario tienen un escenario más amplio,
muebles propios y fondos separados de las animaciones del gato.

- **Decorar (`house_decor*.dart`):** entra desde la brocha en Inicio o con «Decorar» en cualquier cuarto para cambiar colores, ventana, pared, cojín, rincón, alfombra, papel mural y piso (según lo disponible en cada sala). También se agregan hasta 24 objetos por cuarto, de un catálogo de 78, que se arrastran para ordenarlos. Los cambios se ven y se guardan al instante en `catCare.house`. La puerta al patio no se quita y adopta la paleta de la sala.

- **Comida:** abre el refri y elige entre diez alimentos. La puerta se abre con
  animación y muestra sus estantes. Desliza la fila de alimentos; mantén uno
  durante un instante para arrastrarlo. La vista vuelve al gato al iniciar el
  arrastre. También puedes tocar una comida y usar el botón para alimentarlo.
  Cada alimento tiene dibujos, movimientos y efectos propios antes de recuperar
  comida y cariño: croquetas, pescado, churu, atún, salmón, pollo, camarón, huevo,
  calabaza y caldo.
  El refri muestra existencias y permite comprar porciones por 10–40 monedas.
  Alimentar consume una porción; ambos gatos comparten inventario. La migración
  entrega una porción inicial de cada alimento, sin reponerlas al volver a abrir.
- **Baño:** selecciona o arrastra el jabón y frota al gato hasta hacer espuma.
  El jabón gira al frotar y genera burbujas desde el punto de contacto. Cambia a la
  regadera y dirígela libremente: el agua cae desde su posición hasta el suelo,
  con salpicaduras. La espuma permanece donde pasó el jabón y solo desaparece
  cuando el chorro la alcanza; las burbujas a los lados o encima quedan intactas. El agua
  sigue limpiando aunque mantengas el dedo quieto y borra progresivamente las manchas
  de lodo; la limpieza se recupera cuando terminas el enjuague. También puedes
  tocar al gato para aplicar la herramienta elegida.
- **Ropa:** combina cuello (collar/pañuelo), cabeza (gorro), cara (lentes y accesorios faciales, guardados en `ClothingSlot.eyes`) y cuerpo (polera). Las prendas sin comprar se prueban antes de confirmar con «Comprar y aplicar (X monedas)», mostrando total y saldo. Toca otra vez una prenda equipada para quitarla, o toca «Quitar todo». La vista vuelve al probador y el cambio aparece con un pequeño rebote y destellos.
- **Dormitorio:** cada gato conserva su propia habitación. Elige entre cuatro
  paletas, tres camitas, alfombra redonda o de patitas, plantita/libros/juguetes y
  lámpara encendida o apagada. Las cartas que ya tienes pueden convertirse en
  póster. La ventana y la iluminación acompañan el ciclo de día y noche.
- Las caricias en la casita y en el menú de cuidados recuperan cariño.

El armario inicial es gratuito: diez collares y pañuelos, diez gorros, diez lentes
y diez poleras. Las 40 prendas tienen formas y detalles distintos y conservan los
identificadores de las ocho prendas originales para mantener el guardado.
Los cuidados bajan suavemente con el tiempo, con un límite al estar fuera de la app.
No modifican la dificultad de los juegos ni eliminan las mascotas.

## Guardado y dibujos compartidos

`GameStore.catCare` guarda necesidades, fecha, ropa y dormitorio en `rincon.v1`.
`catCare.maru.bedroom` y `catCare.lady.bedroom` mantienen la decoración independiente;
un guardado anterior obtiene canastita verde para Maru y camita nube rosada para Lady.
Los valores inválidos se sustituyen por los valores iniciales de cada gato. El respaldo
incluye también `catCare.foodInventory`, junto con las monedas descontadas por
las compras. Firebase sincroniza el mismo payload de progreso y conserva sus
reglas de acceso por usuario; no necesita una colección ni reglas adicionales. El respaldo
existente de Firebase incluye esos datos. Las partidas antiguas sin ese campo
conservan sus monedas y colección y reciben los valores iniciales de cuidados.

`CatCareScope` distribuye la ropa a todos los `CatActor`. Ascenso Maruzon pasa el
conjunto al dibujante del jugador, su transformación alien y la selección de gato.
La apertura de sobres utiliza el mismo vestuario. La suciedad aparece gradualmente
en todos esos dibujos al bajar la limpieza. Los accesorios siguen las
transformaciones de cabeza y cuerpo; no son imágenes flotantes sobre el personaje.

Para personalizar las prendas, edita el catálogo `lib/cat_care.dart` y los trazados
de `lib/cat_clothing.dart` (anatomía de 100 × 100). Conserva sus identificadores para
mantener las elecciones guardadas. Las ranuras válidas son cuello, cabeza, ojos y
cuerpo; añadir ropa a una ranura incompatible se ignora al cargar los datos.

## Verificación

`test/cat_care_test.dart` comprueba guardado, migración, respaldo y separación entre
gatos, incluyendo dormitorios y pósteres. `test/house_decor_test.dart` y `test/ui_wave_one_test.dart` prueban la decoración, el aviso de gato dormido y las confirmaciones del ropero en 320 × 640 con texto al 200 %. `test/cat_bedroom_test.dart` comprueba
personalización a 320 píxeles y las transiciones de refri y ropa.
`test/cat_care_screen_test.dart` prueba doble toque, botones, arrastre de comida,
baño con el dedo y una pantalla de 320 píxeles. `test/cat_clothing_test.dart` verifica
las 40 prendas en los dibujos normales, alien y sobres, y la actualización de ropa
sin recrear los actores animados. `test/cat_care_art_test.dart` comprueba las diez
comidas, sus animaciones distintas y la suciedad gradual. Los dibujos de alimentos,
refri y herramientas de baño están en `lib/cat_care_art.dart`.
