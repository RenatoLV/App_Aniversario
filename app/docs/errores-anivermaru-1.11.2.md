# Errores pendientes de Anivermaru 1.11.2

**Versión auditada:** Android 1.11.2, compilación 1034, commit `baf6a32`. La auditoría del 30 de noviembre de 2026 identificó siete fallos en los menús. El más urgente afecta a **Nuestro bloc**: en un teléfono pequeño con texto grande, el espacio donde se colocan los recuerdos desaparece por completo.

Las medidas provienen del motor de Flutter y se expresan en píxeles lógicos. [Capturas de Inicio, Bloc y álbum](auditoria-ui-2026-11/auditoria-1.11.2-movil.png) · [Auditoría completa](auditoria-ui-ux-1.11.2.md)

## Prioridad alta

### 1. Nuestro bloc pierde todo el espacio de edición

**Cómo reproducirlo.** En una pantalla vertical de 320 × 640, configura el texto al 200 % y abre **Nuestro bloc** con el mural vacío.

**Qué ocurre.** El título, el estado de conexión y las herramientas ocupan el alto disponible. Con texto normal, el mural mide 223 px de alto. Al duplicar el texto mide **0 px** y la columna se desborda 24 px por el borde inferior. Los botones siguen en pantalla, pero el jugador pierde la superficie donde seleccionar y mover sus notas.

**Cómo darlo por corregido.** Usar la barra compacta cuando falte altura y agrupar las acciones bajo **Crear**. En la misma pantalla, crear una nota, seleccionarla y arrastrarla a otro punto. Deben quedar visibles tanto el mural como el acceso a las herramientas.

### 2. Los rótulos de los juegos se cortan en Inicio

**Corregido y verificado localmente.** Se recorrieron las siete tarjetas y se comprobó el acceso a Jugar en diez combinaciones de tamaño y escala.

**Cómo reproducirlo.** En 320 × 640 con texto al 200 %, desplázate por las tarjetas de juegos en **Inicio** hasta llegar a **Uncanny Cat Golf**.

**Qué ocurre.** El icono y el rótulo superior comparten una fila. Cuando el texto crece, el rótulo rebasa la tarjeta. El recorrido registró seis desbordes horizontales, entre **1,5 y 131 px**. Uno se ve en «GOLF ARCADE Y CAOS GATUNO» antes de entrar al juego.

**Cómo darlo por corregido.** Permitir que el rótulo ocupe dos líneas o pase debajo del icono. Recorrer todas las tarjetas al 100 % y al 200 % y comprobar que cada rótulo se lea completo y que **Jugar** siga accesible.

### 3. Intercambiar cartas puede parecer un botón inactivo

**Corregido y verificado localmente.** Colección y Bloc muestran una SnackBar con acción. Se probaron sesión ausente, error de conexión y cancelación en los dos perfiles. La consulta de cartas se conserva al cancelar. Falta verificar el selector real de Google en Android.

**Cómo reproducirlo.** Con al menos una carta descubierta, sin sesión iniciada y con Firebase no disponible, abre **Colección** y toca **Intercambiar cartas**.

**Qué ocurre.** La colección sigue abierta sin indicar qué pasó. El fallo de acceso queda registrado en el estado de Inicio y el jugador carece de una indicación para continuar. En esas mismas condiciones, **Compartir** en el Bloc llega a mostrar el mensaje técnico «Bad state: Firebase no está disponible».

**Cómo darlo por corregido.** Explicar el problema donde se tocó el botón. Si falta la sesión, ofrecer **Iniciar sesión**. Si falla la conexión, ofrecer **Reintentar**. Probar ambos casos, cancelar el acceso y comprobar que se conserva la carta seleccionada.

## Prioridad media

### 4. El álbum cuenta como carta el hueco de la última página

**Cómo reproducirlo.** Abre **Colección → Momazos Vol. 1** y ve a la última página. Después activa **Mis cartas** en un volumen del que no poseas ninguna.

| Situación | Qué muestra la versión 1.11.2 | Qué debería mostrar |
|---|---|---|
| Vol. 1, con 267 cartas en el catálogo | «267–268 / 268» junto a «Fin del álbum» | «267 de 267» |
| Vol. 2, con 155 cartas en el catálogo | El paginador usa 156 como total | 155 como total |
| «Mis cartas» con cero resultados | El mensaje de álbum vacío y «1–2 / 2» a la vez | El mensaje de álbum vacío, con el paginador oculto |

**Por qué ocurre.** El pie multiplica por dos el número de páginas dobles. Así cuenta también el hueco decorativo de una última página impar. El error afecta al contador que ve el jugador.

**Cómo darlo por corregido.** Calcular el rango con las cartas que contiene la lista filtrada. Probar cero, una y dos cartas, además de la última página de cada volumen.

### 5. Marus vs Zombies anuncia cinco mundos y contiene seis

**Cómo reproducirlo.** Entra en **Patio → Jardín** y lee la presentación de la campaña. Compárala con el catálogo que alimenta el mapa.

**Qué ocurre.** La portada dice «Cinco mundos de aventuras». El catálogo también incluye **Cementerio de los Michis**, con lo que suma seis. El texto quedó desactualizado y describe mal la extensión de la campaña.

**Cómo darlo por corregido.** Obtener la cantidad del catálogo. La portada debe indicar seis en esta versión y reflejar futuros cambios sin tener que editar la frase a mano.

### 6. Los iconos de ayuda y reinicio de Candy carecen de nombre accesible

**Cómo reproducirlo.** Abre **Candy Churu Cat** e inspecciona los dos botones de la cabecera, identificados visualmente con una interrogación y una flecha circular.

**Qué ocurre.** Uno explica cómo jugar y el otro abre la confirmación de reinicio. Ambos carecen de texto de ayuda y de etiqueta semántica en el icono. Quien usa un lector de pantalla necesita conocer la acción antes de activarla.

**Cómo darlo por corregido.** Asignar los nombres **Cómo jugar** y **Reiniciar nivel**. Verificar que el árbol de accesibilidad distingue ambos botones y comprobar en Android con TalkBack que se anuncian al recibir el foco.

### 7. La pausa de Marus vs Zombies deja «Continuar» fuera de la primera vista

**Corregido y verificado localmente.** Diez pruebas de entrada a combate verificaron el HUD. Otras diez recorrieron mapa, combate, pausa, continuar y regreso al mapa.

**Cómo reproducirlo.** En 320 × 640 con texto al 200 %, entra a un combate de **Marus vs Zombies** y abre la pausa.

**Qué ocurre.** El título «Una pausa para tus michis» ocupa cinco líneas. El panel permite desplazarse, pero al abrirlo el jugador tiene que buscar **Continuar**. Durante la entrada al combate también se registraron desbordes verticales de **7 px** en columnas de los indicadores de juego.

**Cómo darlo por corregido.** Acortar el título a **En pausa** y mantener **Continuar** visible desde la apertura. Verificar por separado los indicadores durante el combate. Completar la secuencia de pausar, continuar y volver al mapa con el texto al 200 %.
