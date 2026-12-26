# Juegos en tiempo real

Cómo conecta Bomber a dos jugadores hoy, y qué conviene repetir en los próximos juegos en línea.

## Reglas que ya funcionan

1. **Tu gato manda en tu pantalla.** El movimiento y la bomba se ven al instante; el eco del servidor sobre ti se ignora, salvo al reconectar.
2. **El servidor decide lo que da ventaja.** Bombas, daño, poderes y resultado. Si rechaza algo, el cliente lo retira.
3. **Escuchas por rama** (`members`, `state`, `motion`, `presence`). Un paso del rival no vuelve a enviar la arena completa.
4. **No esperar la respuesta para enviar lo siguiente.** Un giro sale en 40 ms o menos y la marcha cada 100 ms, con seis envíos pendientes como máximo.
5. **Preguntar solo cuando algo se atrasa.** Firebase avisa los cambios; `sync` va cada 8 s, o cada 1 s si falta algo o el rival se desconectó.
6. **Una sola conexión HTTP** para todas las llamadas.
7. **Quieto también cuenta.** Un gato detenido envía su posición cada segundo. El servidor la da por buena hasta 1,5 s, así que no se salva de una bomba por no moverse.
8. **Las reglas limitan cada paso** a la casilla vecina, a la velocidad del jugador y sin atravesar muros. El margen por retraso (0,2 casillas) se gana en 100 ms: escribir más seguido no da más velocidad. Correr con un cliente alterado queda limitado a unas 5,2 casillas por segundo, el doble de lo normal.
9. **Transacciones pequeñas.** `settle` modifica solo `state`; `members`, `motion` y `presence` se leen aparte.
10. **Las salas se limpian solas.** `bomberCleanup` corre cada día a las 05:00 y borra salas de más de una hora e invitaciones vencidas.

11. **Una regla nueva viaja en la sala.** `suddenDeath` se guarda al crearla: así un duelo en curso no cambia de reglas al desplegar.

`functions` se despliega antes que la app. La app nueva con el servidor antiguo funciona, pero sin Muerte Súbita en línea.

## Probar

`node tool/firebase_tests/run_client.cjs` corre un duelo real contra los emuladores. `CLIENT_ONLY=Bomber` corre solo ese caso y `CLIENT_LOG=1` muestra el registro del navegador. No uses `--profile`: en ese modo `firebase_database_web` cancela una escucha al abrir la siguiente.

Los tiempos del emulador no incluyen internet: sirven para detectar errores, no para conocer el retraso real.

## Conexión directa: descartada por ahora

El 25-12-2026 se decidió seguir solo con Firebase, también para los próximos juegos en línea. Si algún día el retraso molesta, la alternativa es que los teléfonos se envíen el movimiento entre ellos con WebRTC (paquete `flutter_webrtc`) y que Firebase siga presentando a los jugadores, decidiendo el resultado y sirviendo de respaldo.

- A favor: evita el paso por el servidor, que es lo que más pesa cuando los jugadores están cerca.
- En contra: agrega peso a la app, muestra la dirección IP al rival, exige cambiar reglas de Realtime Database y algunas redes móviles no permiten la conexión sin un servidor intermedio (TURN), que suele costar dinero.

## Recoger un poder

El teléfono lo recoge a 0,55 casillas (`pickupReach`), dentro del 0,6 del servidor, y envía su posición antes de pedirlo. `bomberMatch` responde `picked`; con `false` el poder vuelve al tablero y se reintenta a los 0,4 s. Un servidor antiguo no manda `picked` y se toma como aceptado.
