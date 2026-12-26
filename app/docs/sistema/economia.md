# Economía

Hay dos monedas, ambas sin valor real y calculadas en el dispositivo. La app no vende ninguna.

- **Monedas:** se ganan en los juegos y compran sobres, comida y ropa. Se copian a la nube.
- **Fichas:** solo existen en Lucky Palace. Se quedan en el dispositivo.

## De dónde salen las monedas

| Origen | Monto |
| --- | --- |
| Block Blaster | 1 por pieza colocada y 5 por línea despejada |
| Wordlady | 100 por palabra |
| Candy Churu Cat | 5 por premio de explosión y 100 al ganar |
| Ascenso Maruzon y Miau Invaders | las recogidas; Miau Invaders suma además 25 por oleada y 60 por jefe; completar la campaña paga 1.000 la primera vez (logro `space:campaign`) y 150 las siguientes |
| Fútbol | 40 por gol; 20 y luego 10 si repites la zona de goles seguidos (`FootballGame.goalPay`; tiros atajados no descuentan). El arquero recuerda tus últimos 16 tiros y patrones de curva mientras la app está abierta (`GameStore.footballKeeperMemory`, no se guarda) |
| Bomber Miau | 5 por moneda y 150 al ganar, con un solo registro por partida |
| Marus vs Zombies | 2 por zombie, 100 la primera victoria del nivel, 25 las repetidas, más premio por mundo |
| Logros | 300 a 2.000, en `GameStore.achievementRewards` |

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
