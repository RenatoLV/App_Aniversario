# Marus vs Zombies

Defensa por carriles de 5 × 9 inspirada en Plantas contra Zombis 2. Código en `lib/marus_zombies/`; guardado en `marusZombies.v1` (`mz_progress.dart`).

## Reparto de archivos

| Archivo | Qué contiene |
| --- | --- |
| `mz_catalog.dart` | Cifras de defensores (`mzCats`), zombis (`MzEnemy`) y poderes (`MzPower`) |
| `mz_levels.dart` | Las 60 misiones y sus oleadas (`MzLevel.spawns`) |
| `mz_simulation.dart` | Motor a paso fijo, sin Flutter ni reloj real |
| `mz_character_art.dart`, `mz_defender_art.dart`, `mz_enemy_art.dart` | Personajes |
| `mz_painter.dart`, `mz_scene_layers.dart` | Jardín, caché de cuadros y proyectiles |
| `mz_game_screen.dart` | Controles, barra de oleadas y panel de poderes |

## Reglas que no se rompen

- `MzCat`, `MzEnemy` y `MzPower` solo crecen por el final: las partidas guardan el índice.
- `MzSimulation.version` sigue en 1. Las partidas antiguas traen `human` en vez de `powers`; `fromJson` acepta ambas.
- El azar sale de `random()` del motor o del generador de `spawns`: la misma misión da siempre la misma invasión, también en Web.
- Maru y Lady salen del modelo común (`WalkingCatPainter`). El jardín solo los viste: `CatPart.head` para las plantas; cuerpo completo con `undead: true` para los zombis.

## Oleadas

`spawns` reparte un presupuesto por oleada: `1 + oleada × (0,39 + paso × 0,013)`, por 1,6 si es grande. Cada zombi cuesta su `threat`. Hay 21 s entre oleadas como máximo.

Cuando queda el 30 % de la vida de una oleada, `_hurry` adelanta la siguiente (3 s; 6 s si es grande). El adelanto se acumula en `rush`: `clock = time + rush` manda en las llegadas y `time` en todo lo demás.

Las oleadas grandes son la última y, desde ocho oleadas, también la del medio. Son las banderas de `MzWaveBar` y las que avisan con «¡Se acerca una gran oleada!».

## Zombis con reglas propias

- **Lady Diario:** sin su diario camina 1,7 veces más rápido.
- **Maru Gatantúar:** golpea cada 2,6 s con 1.500 de daño. A mitad de vida lanza a la diablilla 2,2 casillas adelante. Cierra el Patio y aparece desde la séptima misión de los demás mundos.
- **Lady Diablilla:** poca vida, rápida. Solo llega con el gigante.

## Poderes

Cada uno tiene precio, recarga propia (`powerReady`) y cargas gratis que sueltan los zombis (`freePowers`, máximo tres). **Zarpazo** daña y empuja toda una fila. **Roomba nueva** repone la de una fila que ya la gastó.

## Dibujo

`_actor` guarda cada pose en `MzSceneryCache.actors` (`SpriteCache`, 64 MB): 12 cuadros por vuelta y pocos pasos por pose. Una pose nueva necesita su valor en la clave del caché; si falta, se ve congelada. Las sombras, el hielo y las latas van aparte.

`MzBoardGeometry` es la única fuente de casillas para dibujo y toques. En vertical limita el alto para que las casillas no se estiren.

## Dificultad

`test/marus_zombies/campaign_test.dart` exige que una estrategia fija gane las 60 misiones sin poderes. `support/gameplay_probe.dart` tiene nueve formas de jugar para comparar cambios. Con las cifras actuales, de 60 misiones ganan: referencia 59, ofensiva 57, sin atún 51, moderada 47 y tardía 33.
