# Miau Invaders

Juego por oleadas: 5 niveles, cada uno con dos formaciones y un jefe, y después sigue sin fin.

## Archivos

| Archivo | Contenido |
| --- | --- |
| `space_invaders_game.dart` | Reglas, sin Flutter. Avanza con `step(dt)` y avisa con `pendingEvents` |
| `space_invaders_screen.dart` | Menú, sonidos, teclado y pago de monedas |
| `space_hud.dart` | Marcador, barra de jefe, avisos de poder y botones |
| `space_defeat_overlay.dart` | Mensaje al perder: quién ganó, cuánto faltó, monedas y consejo |
| `space_victory_overlay.dart` | Final de la campaña |
| `space_invaders_painter.dart` | Ordena la escena y dibuja carteles, haz y Zarpazo |
| `art/space_ink.dart` | Trazo común: borde ciruela, ojos, huellas, corazones y textos |
| `art/space_world_art.dart` | Los cinco mundos |
| `art/space_foes_art.dart` | Enemigos y jefes |
| `art/space_ship_art.dart` | Naves de Maru (azul) y Lady (rosada), con los gatos y la ropa de la app |
| `art/space_shield_art.dart` | Refugios de energía y su generador |
| `art/space_shots_art.dart` | Disparos, monedas, latas de poder y partículas |

## Estilo

Los enemigos son cosas de las que un gato desconfía: ovillos, peces de lata, pepinos, aspiradoras, cascabeles. Todo se dibuja con `SpaceInk` para que combine con Maru y Lady. Lo que hace daño nunca comparte forma con los premios: los premios son latas y monedas con huella.

## Proporciones

La esencia es la del Space Invaders clásico: formación ordenada, piezas pequeñas y mucho espacio para esquivar. La arena mide 360 × 490.

| Elemento | Medida |
| --- | --- |
| Nave | 60–64 de ancho (15–18 %). `shipHalfW` es su mitad y define hasta dónde puede moverse |
| Compañera en Dúo | A `partnerGap` de distancia y más pequeña (`partnerScale`), para no taparse |
| Jefe | 20–25 % del ancho (`bossScale`) |
| Golpe a un jefe | `SpaceEnemy.hitBoxes`: cajas propias que siguen la silueta de cada jefe. Un disparo que pasa por un hueco no cuenta |
| Pantalla | Marcador cerca del 7 %, combate más del 76 %, controles cerca del 10 % |

`SpaceInvadersPainter.viewOf` decide qué se ve: la arena se apoya abajo y lo que sobra en pantallas altas es cielo. No cambia las reglas ni la dificultad. La compañera apunta un poco hacia adentro para que separarla no haga el juego más fácil.

## Color y forma

- **Cian:** Maru, sus disparos y la energía. **Rosado:** Lady y las vidas. **Dorado:** monedas y premios.
- **Disparos propios:** delgados, claros y sin borde. **Enemigos:** redondeados, con borde oscuro y halo rojo. Se distinguen por la forma, no solo por el color.
- **Garras:** cada bala es un solo rasguño. Con tres por bala, las ráfagas parecían peines.
- **Refugios:** cian entero, violeta con un golpe y rojo agrietado con dos.

## Mundos

Tres capas que se mueven distinto con la nave: cielo y nebulosas, planetas y horizonte, y partículas. Lo grande va sobre la formación o bajo la nave, nunca detrás del combate. Lo fijo se graba una sola vez (`Picture`), y se vuelve a grabar solo si cambia el tamaño de la pantalla.

## Rendimiento

Solo la arena se redibuja en cada cuadro (`repaint`). El marcador y los botones se reconstruyen cuando cambia algo que muestran (`SpaceHudState`): si agregas un dato al marcador, súmalo ahí o no se actualizará. Las partículas tienen un tope y los textos repetidos se guardan.

## Entradas y jefes

- **Formación:** `enterTimer` (1 s). Los enemigos no disparan ni reciben daño.
- **Jefe:** `bossIntro` (3,8 s): alarma con su sombra, llegada propia de cada uno y cartel con su nombre. Nadie dispara y el jefe es invulnerable.
- **Enojo:** al bajar de la mitad de la vida, una sola vez (`bossRage`, 1,3 s). Desde ahí usa un ataque especial cada 6,5 s, siempre con una salida.
- **Derrota:** `bossFall` (1,7 s) de explosiones antes de pasar de nivel. La campaña se marca completa al caer el último jefe, no al terminar la explosión.

`skipEntrances()` salta las entradas en pruebas y simulaciones.

## Dificultad

`_paces` define cada nivel: probabilidad y pausa mínima entre latas de poder, y qué parte de los disparos sale del enemigo que está sobre la nave. Los primeros niveles dan pocas latas porque sus enemigos son débiles; los últimos dan más porque hacen falta. Un ovni suelta lata el 40 % de las veces. Las armas duran 4,5 s (la triple 4,75 s) y el dúo 5 s, con tope de 10 s. `_tamed` recuerda el arma usada en el nivel para que repetir la misma lata la evolucione a nivel 2 sin exigir que coincidan activas al mismo tiempo. Los enemigos `diver` marchan en formación hasta que vence su `diveTimer` y despegan escalonados.

- **Provisiones del jefe:** un corazón al llegar y un arma al enojarse. Sin ellas, bajar las latas vuelve injustos a los jefes.
- **Refugios:** 3 golpes por bloque. Se reparan un punto al pasar de nivel, no entre oleadas.
- **Bajada:** la formación baja según lo que caminó (5 a 13). Con una bajada fija, las formaciones anchas aterrizaban en 15 s y terminaban la partida con corazones de sobra.

Medido con 150 partidas simuladas por nivel, empezando cada uno con 3 corazones, antes y después de acortar los poderes y cargar el Zarpazo con 15 aciertos:

| Nivel | Lo pasa | Tiempo con poder | Un Zarpazo cada |
| --- | --- | --- | --- |
| 1 | 99 % → 99 % | 58 % → 28 % | 30 s → 12 s |
| 2 | 76 % → 95 % | 57 % → 27 % | 24 s → 12 s |
| 3 | 62 % → 75 % | 55 % → 24 % | 22 s → 11 s |
| 4 | 44 % → 49 % | 64 % → 31 % | 19 s → 11 s |
| 5 | 28 % → 19 % | 65 % → 32 % | 21 s → 11 s |

Al ajustar el golpe a la silueta de los jefes, los niveles 3 y 4 bajaron unos 5 puntos (70 % → 65 % y 49 % → 44 %); los demás se movieron 2 puntos o menos. Se comparó con el mismo simulador, el mismo día.

Con `pawShots` en 35 el Zarpazo tarda unos 25 s, pero los niveles 3 a 5 casi no se pasan (9 %, 2 % y 0 %).

Son de un jugador casual simulado (reacciona en 0,24–0,40 s y se equivoca el 18 % de las veces): sirven para comparar cambios, no para predecir a una persona.

## Mensaje al perder

`SpaceInvadersGame.defeat` guarda la causa. Las monedas que muestra son todas las que pagó la partida (`_runCoins`), no solo las recogidas. **Reintentar** vuelve al nivel donde se perdió, no al que se eligió al empezar.

## Zarpazo y rachas

- El Zarpazo se carga con `pawShots` (15) disparos que den en un enemigo, con una pausa mínima `pawShotGap` (0,19 s) entre recargas para que Fuego rápido no lo llene dos veces en 4 s; nunca carga con el tiempo. Un disparo triple, láser o doble cuenta una vez (`SpaceVolley`).
- `tryMiau()` quita 5 de vida a cada enemigo y 16 al jefe, y borra los disparos rivales. Lo que derriba no recarga.
- La racha se pierde a los 1,7 s sin derribos o al recibir daño. No da monedas ni puntos.
- En teclado, `Esc` y `P` pausan la partida y el foco se recupera al cerrar Pausa o Ayuda.

## Animaciones reducidas

El pintor usa `_t = 0`: sin sacudida, vaivén ni parpadeo. Los avisos (alarma, haz y cartel) se mantienen, porque informan.

## Sin fin

Al completar la campaña se abre como un nivel más. El logro `space:level8` pide llegar al nivel 8. El segundo nivel de un arma tiene dibujo propio: el láser, por ejemplo, pasa a dos hebras doradas.

Abrir la ayuda o el sonido detiene el juego sin mostrar la pausa.
