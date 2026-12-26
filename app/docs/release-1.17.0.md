# Anivermaru 1.17.0

## Clasificaciones, intercambios y sincronización
- **Clasificaciones en vivo funcionando:** se incorporaron y desplegaron todos los índices compuestos de Firestore (`game_scores`, `card_trades` y `bloc_requests`), incluido el índice ascendente para el puesto personal. El diálogo de clasificación ahora espera la subida de récords al abrir o reintentar, muestra botón «Iniciar sesión» cuando falta cuenta, formatea puntajes con puntos de miles, soporta caché sin falsos avisos de desconexión y evita quedar a medias si se cancela el apodo.
- **Intercambios de cartas sin conflictos falsos:** aceptar una propuesta ahora actualiza tu inventario local y la vitrina pública compartida automáticamente sin disparar el diálogo de conflicto de guardado.
- **Sobres y garantías más justas:** el sobre 25 ya nunca degrada una carta Mítica a Legendaria; «Saltar repetidas» respeta variantes nuevas (incluidos foils dorados y plateados); el lote de 10 incluye resumen en grilla y «Abrir otros 10»; y las misiones/logros de sobres se acreditan al instante al terminar de abrir.

## Misiones de hoy, logros, economía y reciclaje
- **Misiones diarias y 24 logros con progreso:** cada día aparecen 3 misiones distintas en Inicio (+60 monedas cada una y +120 al completar las tres) junto a la pantalla completa de Logros con barra de avance para todos los juegos, Colección y La Casita.
- **Reciclaje de repetidas:** en Colección ahora puedes reciclar copias normales sobrantes con confirmación, conservando siempre tu mejor copia y todos los acabados foil.
- **Economía rebalanceada:** Block Blaster pasa a 2 monedas por pieza, 10 por línea y +15 por tablero limpio; Fútbol a 25/12/6 por gol más una diana dorada cada 4 tiros (+15); Bomber a 90/150/220 según dificultad (150 en línea); y repetir niveles en Marus vs Zombies sube a 40.

## Mejoras en los juegos, Patio y Casita
- **Wordlady:** más de 660 palabras sin repetir hasta agotar la bolsa, Palabra del día (+150 monedas, guardando en espera tu partida libre), estadísticas de racha/intentos, teclado fijo abajo con tecla `⌫` más cómoda y contraste AA en amarillo, «Copiar resultado» accesible al terminar la ronda, recuperación de foco en PC y botón «Reintentar» si falla el diccionario.
- **Block Blaster:** 15 formas sin bandejas triplicadas, puntaje progresivo por múltiples líneas, bono de tablero limpio y racha con tolerancia de 3 piezas mostrada con patitas.
- **El Patio y La Casita:** pelotita interactiva para pases entre Maru y Lady, mariposas de día / luciérnagas de noche y macetero de hierba gatera (+60 monedas cada 3 riegos diarios). Se corrigió que apagar la luz del dormitorio durmiera a los gatos en otros juegos, resultados o el Ropero.
- **Marus vs Zombies:** los invasores (incluido el Loro) ya no mueren solos al entrar al agua en Piratas, los efectos de combate suenan en los 6 mundos, el mapa suma botón de Audio y las misiones diarias cuentan bien al jugar niveles seguidos.
- **Ascenso Maruzon:** salir desde pausa ya no deja muda la app, el cohete da un breve margen al terminar para evitar muertes instantáneas y la nieve navideña aparece solo en diciembre.
- **Candy Churu Cat:** glaseado y gelatina respetan daño de una capa por explosión, los rayos ya no dañan filas vecinas de bloqueadores, el ovillo mágico se dibuja simétrico y rejugar el nivel 20 conserva tu nivel infinito.
- **Bomber Miau y Raspes:** recogida de poderes en línea sincronizada antes de pedir al servidor y confirmación antes de abandonar una partida en línea; en Patita de la Suerte el saldo espera a revelar el boleto (sin spoiler) y avisa con claridad cuando faltan fichas.

## Cohesión, PC/Web, sonido y español de Chile
- **Sonido propio:** 11 efectos nuevos para Bomber Miau, Fútbol de patitas, raspado, combos y errores, más música dedicada en Bomber y Fútbol.
- **Componentes compartidos y controles de PC:** medallas de monedas (`CoinBadge`), pausa (`GamePauseSheet`), selector de gato (`CatSelector`) y atajos `Esc` / guías de teclado unificados en toda la app, con anchos adaptados en Patio y Colección y una pasada completa de español de Chile.
