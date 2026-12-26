# Bomber Miau

> Ficha técnica y mapa de archivos en [docs/sistema/bomber-miau.md](docs/sistema/bomber-miau.md); arquitectura de red en [docs/sistema/tiempo-real.md](docs/sistema/tiempo-real.md).

Duelo de dos gatos en una arena de **11 × 13** con entradas libres junto a ambos puntos de inicio (el cliente adapta el tablero al tamaño que envíe el servidor, por compatibilidad con despliegues previos de 13 × 15). Hay monedas personales de 5 en el mapa, **90 / 150 / 220 monedas por victoria** contra la IA según la dificultad (**150 en línea**) y logros únicos de 500 y 1.500 monedas al ganar 5 y 10 partidas. Los premios se consolidan con `rewardBomber(partida, coins, won, winCoins: ...)` en un solo registro (`bomberClaim`) dentro de `rincon.v1`, sin acumular recibos por partida.

## Arenas, gatos y dificultad

- **Cuatro arenas** con paletas y recorridos distintos: *Jardín de patitas*, *Azotea lunar*, *Dulce despensa* y *Templo del sol*, mostradas también con vista previa viva en el menú (`bomber_screen.dart`).
- **Cuatro personajes** con las mismas estadísticas: Maru, Lady, Milo y Nube. Maru y Lady usan el modelo compartido de `lib/cat_character.dart` (`WalkingCatPainter` en `bomber_cats.dart`) y conservan su ropa de la casita incluso en partidas en línea; Milo y Nube reutilizan el mismo modelo con otro pelaje.
- **IA sin conexión en tres niveles** (`BomberLevel` en `bomber_ai.dart`): **Fácil**, **Normal** y **Difícil**. Cambian el ritmo, tiempo de reacción, espera entre bombas y estrategia (juntar poderes, perseguir o encerrar).

## Controles y poderes

- Movimiento en cuatro direcciones a velocidad completa con giro anticipado antes de llegar a la esquina.
- **Táctil (`bomber_controls.dart`):** palanca flotante que aparece donde se apoya el pulgar y botón de bomba simultáneo. En **Opciones** se puede cambiar a flechas fijas y activar **modo zurdo**. Las preferencias se guardan solo en ese dispositivo en `bomber.settings`.
- **Computador / web:** WASD o flechas y barra espaciadora.
- **Bombas y fuego:** explotan a los 2,8 s, se detienen en paredes, rompen la primera caja y provocan cadenas. El fuego daña durante 650 ms desde la detonación programada y mantiene llama visible hasta cerrar el daño. Una bomba que llega con retraso permite salir si el gato todavía toca su casilla, sin dejar reingresar.
- **Seis poderes:**
  - *Ovillo:* +1 alcance (máximo 5).
  - *Atún:* +1 bomba simultánea (máximo 3).
  - *Pez:* más velocidad (máximo 1,5×).
  - *Caja:* atravesar cajas durante 4 s (al terminar permite salir de la caja actual sin teletransporte).
  - *Patita de la suerte:* protege de un impacto.
  - *La tortita:* escudo durante 5 s.

## Partidas en línea

Requiere iniciar sesión con Google. Permite buscar rival en una **cola única** (sorteando entre las arenas elegidas por ambos jugadores) o buscar otro jugador por nombre (`PeopleSearch`) para enviarle una invitación; el destinatario puede aceptar o rechazar desde el menú de Bomber Miau (rechazar avisa y cierra la sala). Durante la espera de 60 s se puede practicar contra la IA sin perder el turno en la cola, y al terminar un duelo en línea se ofrece **revancha** directa con el mismo rival (`rematch`). Las partidas duran tres minutos con cuenta atrás inicial y diez segundos de margen tras desconexión.

Firebase Realtime Database comparte `members`, `state`, `motion` y `presence` en escuchas separadas por rama (`bomber_network.dart`). El movimiento local se muestra de inmediato y los giros se envían en 40 ms o menos (marcha cada 100 ms), sobre una sola conexión HTTP reutilizada. Las Cloud Functions `bomberMatch`, `bomberBomb` y `bomberContact` validan emparejamiento, invitaciones, cuenta atrás, bombas, poderes, contacto tardío con fuego y resultado.

## Pruebas

- Lógica, simulación y niveles de IA (desde `app/`):
  `flutter test test/bomber_test.dart test/bomber_play_test.dart`
- Motor del servidor (desde `app/functions/`):
  `npm test`
- Emuladores Firebase y duelo real de navegador (desde `app/`):
  `firebase emulators:exec --project demo-cumplemes --only auth,firestore,database,storage,functions "node tool/firebase_tests/run_all.cjs"`
  y con emuladores encendidos: `CLIENT_ONLY=Bomber node tool/firebase_tests/run_client.cjs`
