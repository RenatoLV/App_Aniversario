# Economía

Hay dos monedas, ambas sin valor real y calculadas en el dispositivo. La app no vende ninguna.

- **Monedas:** se ganan en los juegos y compran sobres, comida y ropa. Se copian a la nube.
- **Fichas:** solo existen en Lucky Palace. Se quedan en el dispositivo.

## De dónde salen las monedas

| Origen | Monto |
| --- | --- |
| Block Blaster | 2 por pieza colocada, 10 por línea y 15 más si el tablero queda vacío |
| Wordlady | 100 por palabra y 150 por la palabra del día |
| Candy Churu Cat | 5 por premio de explosión y 100 al ganar |
| Ascenso Maruzon y Miau Invaders | las recogidas; Miau Invaders suma además 25 por oleada y 60 por jefe; completar la campaña paga 1.000 la primera vez (logro `space:campaign`) y 150 las siguientes |
| Fútbol | 25 por gol; 12 y luego 6 si repites la zona de goles seguidos (`FootballGame.goalPay`; tiros atajados no descuentan). Cada cuatro tiros aparece la diana dorada, que suma 15 si la pelota entra por ella. El arquero recuerda tus últimos 16 tiros y patrones de curva mientras la app está abierta (`GameStore.footballKeeperMemory`, no se guarda) |
| Bomber Miau | 5 por moneda y, al ganar, 90, 150 o 220 según la dificultad (`BomberLevel.winCoins`); en línea, 150. Va con un solo registro por partida |
| Marus vs Zombies | 2 por zombie, 100 la primera victoria del nivel, 40 las repetidas, más premio por mundo |
| Misiones de hoy | 60 por cada una y 120 más al completar las tres |
| Hierba gatera del patio | 60 cada tres riegos, uno por día |
| Reciclar repetidas | 3 a 500 por copia según rareza (`GameStore.recycleCoins`) |
| Logros | 200 a 2.500, en `GameStore.achievementRewards` |

## Misiones y logros

- `lib/daily_goals.dart` define las misiones. Cada día salen tres de lugares distintos, las mismas para todos, y ninguna se repite al día siguiente. Los juegos de azar quedan fuera a propósito.
- `GameStore._advance` suma avance desde los mismos métodos que pagan cada juego, así que un juego nuevo solo agrega su valor a `DailyGoal` y una llamada. Se guarda en `rincon.v1` (`daily`).
- `lib/achievements.dart` calcula cuánto falta para cada logro leyendo lo ya guardado. `settleAchievements` paga los alcanzados al volver a Inicio, incluidos los que se cumplieron antes de existir el logro.
- En las pruebas las misiones están apagadas (`test/flutter_test_config.dart`): si no, las monedas dependerían de la fecha.

## Reciclar repetidas

`GameStore.recyclable` ofrece solo copias normales sobrantes. Siempre queda la mejor copia de cada carta y nunca se tocan los foils. Reciclar debe valer menos que un sobre: `test/daily_goals_test.dart` abre 6.000 y lo comprueba. Si subes un valor, corre esa prueba.

La pantalla de reciclaje separa por rareza y deja sin marcar desde legendaria.

## Premios que no son monedas

Lucky Palace entrega dos objetos para la casita (`viprug` y `lucky777`), una vez cada uno. No se venden ni se devuelven, así que no abren otra vía de fichas a monedas. El regalo de Maruversary se cobra una vez por año juntos (`claimMaruversaryGift`).

## En qué se gastan

- Sobre: 20, y sube 5 por cada uno abierto en el día hasta 70. Sobre celestial: 5.000.
- Pista de Wordlady: 50.
- Comida y ropa de los gatos.
- Fichas del casino.

## Entre monedas y fichas

| Paquete | Monedas | Fichas | Monedas por ficha |
| --- | ---: | ---: | ---: |
| Bolsa | 200 | 50 | 4,0 |
| Montón | 525 | 150 | 3,5 |
| Cofre VIP | 1.200 | 400 | 3,0 |

De fichas a monedas solo se pasa con los premios del catálogo, **cada uno canjeable una vez**. Por eso las fichas gratis (ruleta y recarga) no generan monedas sin límite. Mantén esa regla: un premio repetible en monedas rompería la economía.

Fuentes gratuitas de fichas: 500 iniciales, 500 al quedar con menos de 25 y sin giros gratis, y la ruleta diaria (25 a 250; promedio 78,75).
