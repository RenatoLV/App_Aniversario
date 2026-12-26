# Lucky Palace

Tragamonedas, raspes, ruleta diaria y tienda de premios. Los cuatro comparten una billetera de fichas (`LocalLuckyWallet`, registro `local.wallet`).

## Piezas

| Archivo de `lib/lucky_palace/` | Responsabilidad |
| --- | --- |
| `engine/` | Rodillos, líneas, pagos y resultado. Sin interfaz ni guardado |
| `data/local_lucky_repository.dart` | Prepara, cobra y recupera un giro |
| `data/lucky_prize_repository.dart` | Compra de fichas y canje de premios |
| `data/lucky_daily_wheel.dart` | Ruleta: un giro por día calendario |
| `data/lucky_stats.dart` | Resumen «Tus jugadas», calculado desde los recibos |
| `lucky_tempo.dart` | Ritmo de cada tirada |
| `lucky_demo.dart` | Cuadro de animación en un instante dado |
| `art/` | Dibujo del gabinete, símbolos, celebración y ruleta |
| `lucky_palace_screen.dart` | Pantalla del tragamonedas y giro automático |
| `lucky_prize_screen.dart`, `lucky_prize_reveal.dart` | Tienda y ceremonia de entrega |

## Regla principal: primero se confirma, después se anima

1. `prepare()` sortea y guarda la intención.
2. `execute()` cobra, paga y escribe el recibo en una sola transacción.
3. La pantalla anima un resultado que ya está guardado.
4. `acknowledge()` marca el recibo como visto.

Si la app se cierra en cualquier punto, `recover()` devuelve el mismo resultado sin cobrar otra vez. La ruleta y los canjes siguen la misma idea.

**Ninguna animación puede sortear, cambiar un premio ni modificar probabilidades.**

## Ritmo de una tirada

El arte usa una línea de tiempo fija de 6,2 s: los rodillos paran entre 2,00 y 2,88 s, y el resultado se muestra a los 3,35 s. `LuckyTempo` la estira o comprime sin tocar el arte:

| Caso | Efecto |
| --- | --- |
| Dos Scatter a la vista y rodillos pendientes | Cada rodillo restante frena 0,7 s más y se ilumina |
| Sin premio | Termina en 3,95 s |
| Premio de 20 veces la apuesta o más | Un segundo extra de celebración |
| Modo Turbo | Acorta la tirada a ~1,5 s (2,7 s en premios grandes para que alcancen a verse) |

El botón principal muestra «Girar · 25» y en web responde a la barra espaciadora. En Patita de la Suerte hay botón directo «Otro igual · 10», aviso de ruleta diaria, pincel proporcional al boleto y máscara optimizada (`scratch_mask.dart`). En Premios, los ya canjeados se agrupan abajo y los controles 360° miden al menos 48 × 48.

El suspenso aparece solo si el tercer Scatter todavía es posible. No se muestran «casi premios» falsos.

Mientras giran los rodillos, el marcador, los giros gratis y el cartel «Costo» muestran los valores **anteriores** al resultado (`shownBalance`, `shownFreeSpins`). Un dato nuevo en esa pantalla debe respetarlo.

## Celebraciones

| Premio | Presentación |
| --- | --- |
| No supera el costo | Línea e importe, sin fiesta |
| Mayor que el costo | «¡PREMIO!» con confeti |
| Desde 20 veces la apuesta | «¡GRAN PREMIO!» y lluvia de monedas |
| Desde 50 veces la apuesta | «¡PREMIO LEGENDARIO!» y lluvia de monedas |

## Ropa de los gatos

`casinoOutfit(context, cat)` usa la ropa de la casita. El traje VIP solo llena los espacios vacíos.

## Giro automático

Son 10 giros. Se detiene con giros gratis, gran premio, fichas insuficientes, un error, una pausa, al girar a mano, al abrir raspes o premios y al salir de la app. No quites estos cortes: devuelven el control a la persona.

## Ruleta diaria

Ocho casillas del mismo tamaño y la misma probabilidad: 25, 100, 40, 75, 30, 250, 50 y 60 fichas. Usa un único registro (`wheel.daily.v1`) que se sobrescribe. El día se toma del reloj del teléfono, así que cambiar la fecha permite repetir; se acepta porque las fichas no valen dinero.

## Números vigentes

- Tragamonedas: 5 × 3, cinco líneas, 25 fichas por giro. Retorno teórico: 98,64 %.
- Raspes: 10 fichas por boleto. Retorno teórico: 97,49 %.
- 3, 4 o 5 Scatter dan 5, 8 o 12 giros gratis, con máximo de 50 por bonus.

`LuckyRules.candidate` y las reglas v1 de raspes son inmutables: los recibos antiguos se validan con ellas. Para cambiar pagos, crea una versión nueva y vuelve a calcular el retorno con `tool/lucky_rewards_v2_audit.dart`.

## Raspes: saldo a la vista

El premio se guarda al abrir el boleto, pero la billetera lo esconde (`shownBalance`) hasta revelarlo. Con menos de 10 fichas, el botón abre «Te faltan fichas», con recarga y Premios; no es un error de guardado.

## Límites conocidos

- Fichas, partidas e historial no se copian a la nube. Al reinstalar vuelven a 500 fichas; los premios entregados sí se conservan.
- La billetera es del dispositivo, no de la cuenta. Los canjes sí se separan por cuenta.
- El historial guarda todos los recibos y se lee completo. Si crece mucho, habrá que resumirlo.

## Movimiento reducido

Con las animaciones desactivadas en el sistema, los rodillos, la ruleta y la ceremonia pasan directo al resultado. El giro automático espera 1,2 s entre rondas para que se alcance a leer.

## Pruebas

```powershell
C:/src/flutter/bin/flutter.bat test test/lucky_tempo_wheel_test.dart test/lucky_casino_show_test.dart
```

Con `--dart-define=LUCKY_CAPTURE=<carpeta>` la segunda guarda capturas PNG de cada momento.

## Copia para Inicio

`LuckyMirror` (`data/lucky_mirror.dart`) guarda en `lucky.menu.v1` las fichas y el día de la última ruleta gratis. Se actualiza sola mientras la base esté abierta. Es solo para mostrar: los pagos siempre los decide la base. No se sube a la nube.

## Avisos en pantalla

- `lucky_free_frame.dart`: marco dorado durante los giros gratis, con lo ganado en la serie.
- La ruleta dice cuánto falta para el próximo giro (`wheelWait`).
- El raspe barre lo que queda en 480 ms al revelar el 60 %. Todo esto se dibuja después del sorteo.
