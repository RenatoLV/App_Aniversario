# Anivermaru · ampliación de la auditoría de interfaz

La referencia es la build 1034. Las correcciones descritas son locales. Los siete fallos originales y sus pasos están en [el informe de errores](errores-anivermaru-1.11.2.md).

## Decisiones para la próxima entrega

| Prioridad | Evidencia y decisión | Cómo comprobar el resultado |
| --- | --- | --- |
| Ahora · catálogo de Inicio | Seis rótulos excedían sus tarjetas a 320 × 640 al 200 %. La fila compartía un icono de 48 px y un texto sin ancho máximo. Se reserva el ancho del icono y el rótulo puede ocupar varias líneas. | Recorrer hasta Golf, leer el rótulo completo y alcanzar «Jugar». Repetir en 360 × 800 al 130 % y 150 %, 390 × 844 al 100 % y tableta vertical. |
| Siguiente · intercambio y Bloc compartido | Ambos flujos necesitan distinguir falta de sesión, cancelación y pérdida de conexión. El botón debe explicar el problema en la pantalla que lo contiene. | Cancelar el acceso y conservar la carta seleccionada. Simular pérdida de red y usar «Reintentar» desde allí. Usar «Iniciar sesión» solo cuando falte la sesión. |
| Siguiente · pausa | En el perfil pequeño, los indicadores se desbordan y «Continuar» queda fuera de vista. La prioridad de lectura debe ser el estado del juego seguido por la acción. | Pausar y reanudar con un toque visible desde la apertura. Repetir con partida guardada. |
| Siguiente · Wordlady | La Q mide 26,4 px de ancho en el perfil pequeño y 33,4 px en el normal. El ancho de diez teclas de 48 px supera el disponible en ambos teléfonos. | Probar una alternativa de entrada y conservar visible la palabra en curso. Mostrar una pista visual y un nombre accesible para acierto, letra desplazada y letra ausente. |

## Navegación, economía e interacción

| Propuesta | Qué conservar o cambiar | Criterio para decidir |
| --- | --- | --- |
| Acceso a juegos y «Continuar» | Probar primero un acceso «Juegos» cerca de «Cuidar» y una única acción para retomar la partida guardada. Mantener el regalo del día 21 y un destino definido si todavía no hay partida. | Desde Inicio, encontrar Bomber o Casino y volver al mismo punto del catálogo. Comparar los pasos con el recorrido actual. |
| Barra superior y títulos | Ya existen tooltips para logros, sonido y actualización. El logo usa un tamaño base y un FittedBox que puede reducir las letras. Verificar legibilidad y orden de foco antes de pasar acciones a «Más». | Con TalkBack, oír cada acción una sola vez. Con texto grande leer nombre y saldo. Revisar los títulos de Candy y del álbum en sus propias pantallas. |
| Billetera y lenguaje | Mostrar monedas y fichas por separado, con el uso de cada una. Probar «Canjear» cuando el jugador cambia fichas por un premio. | Ante un cofre de 400 fichas, identificar moneda, precio y saldo posterior antes de aceptar. Cancelar debe conservar ambos saldos. |
| Confirmaciones | Reservar «Deshacer» para operaciones efectivamente reversibles. Un sobre cuyo contenido ya se reveló requiere definir qué pasa con sus cartas antes de ofrecer esa acción. | Reintentar o reabrir la app después de una compra y comprobar inventario y saldo. |
| Vacío, error y carga | Empezar por intercambio. Extraer un componente común cuando dos pantallas compartan acción y recuperación. Tuteo, frases breves y una salida concreta. | El álbum filtrado vacío debe permitir quitar el filtro. La espera y la falta de resultados deben distinguirse. |
| Gestos, háptica y movimiento | Ya hay llamadas a HapticFeedback en Bloc/juegos y revelación de cartas. Verificar cuándo se sienten en Android. Probar una pista inicial descartable, movimiento de notas por pasos y giro de página sin animación con movimiento reducido. | Mover una nota y cambiar de página con una sola mano. Volver a entrar y comprobar que la pista descartada sigue descartada. |
| Contraste | Medir cada combinación real de texto y fondo, incluido el estado de sincronización sobre crema. Registrar color, tamaño, estado y razón medida. Elevar el tamaño sin comprobar el contraste deja la prueba incompleta. | Verifica los textos secundarios con objetivo 4,5:1 y repite inmediatamente después de cambiar color o tamaño. |
| Identidad visual y juegos externos | Unificar primero la salida y el retorno. Conservar créditos legibles de Golf y comprobar la orientación efectiva en Android antes de indicar que se gire el teléfono. | Entrar, volver y recuperar el punto de partida sin perder el estado. Decidir el tema oscuro global después de probar esta transición. |

## Verificaciones que requieren dispositivo, datos o una decisión del propietario

- **Distribución y firma.** Verifica en privado que el respaldo cifrado del keystore se puede recuperar y que otra APK firmada se instala sobre la versión anterior. No guardar contraseñas ni material de firma en esta auditoría. Definir el público previsto antes de evaluar licencias, créditos y requisitos de la tienda.
- **Guardados.** Preparar copias de prueba de formatos históricos reales. Migrarlas preservando notas con fotos, cartas por variante, saldos y récords. Repetir tras cerrar durante el guardado. Introducir una versión de esquema cuando exista una migración concreta. Un número de versión de la app por sí solo no identifica el formato de todos los datos.
- **Salas y privacidad.** Verifica con dos cuentas entrar, salir, usar un código vencido y usar un código anterior tras rotarlo. Acordar si borrar una nota elimina el contenido para ambos y qué debe incluir una exportación. Probar con fotos de muestra.
- **Costo, batería y fallos.** Medir sesiones comparables de Bloc y Bomber, también en segundo plano. Registrar duración, documentos leídos y tráfico antes de decidir una alerta o cambiar los listeners. Evaluar Crashlytics con un fallo controlado y revisar qué datos se envían antes de habilitarlo.
- **Cobertura visual.** Las dimensiones de widget se expresan en píxeles lógicos. Verifica por separado la opción de Android «Tamaño de pantalla», el teclado real, TalkBack, audio y vibración. Para las cinco capturas de referencia, fijar tipografías, fecha, inventario y estado de animación antes de aceptar imágenes base.
- **Textos y componentes.** ARB facilita mantener el español y los plurales. Las cantidades como el número de mundos deben seguir viniendo del catálogo. Priorizar los textos de acceso y errores antes de migrar todo el inventario de cadenas.

Las notificaciones de pareja, los recuerdos de hace un año y las metas compartidas son ideas opcionales. Para una primera prueba, «Hace un año hoy» se puede evaluar con notas locales fechadas. Un aviso sobre notas compartidas requiere decidir qué se ve en la pantalla bloqueada.
