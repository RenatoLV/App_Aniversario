# Aniversario

La aplicación Flutter está en `app/`. Al trabajar desde la raíz, consulta las skills del proyecto en `app/.agents/skills/<nombre>/SKILL.md` según la tarea. Las revisiones de origen están en `app/.agents/skills-lock.json`.

Para pantallas adaptables, animación y accesibilidad, consulta las tres guías de Flutter. Usa `ui-ux-pro-max` como referencia de diseño y `systematic-debugging` para investigar regresiones. `design-mobile-apps` integra el servicio externo Sleek para prototipos solicitados.

La lógica del sistema (guardado, economía, Lucky Palace y cómo agregar un juego) está en `app/docs/sistema/README.md`. Léela antes de tocar esas áreas y actualízala en el mismo cambio.

## Correcciones de Flutter

- Trabaja primero en el fallo de mayor prioridad. Haz cambios pequeños y reversibles y conserva los refactors para cuando se pidan.
- Comprueba en el repositorio los nombres de archivos, widgets y APIs. Si falta código, pide el archivo y el fragmento concreto con un máximo de tres preguntas.
- Entrega en orden la causa raíz (hasta cinco líneas), la prueba Dart que reproduce el fallo, el cambio mínimo con su archivo, la verificación manual y los riesgos. Cierra con una checklist de tres a cinco puntos.
- Para cambios de interfaz, prueba 320 × 640 con texto al 200 % y 390 × 844 con texto normal. Comprueba desbordes, acciones utilizables y objetivos táctiles de al menos 48 × 48 píxeles lógicos.
- Deja crecer los textos con el espacio disponible. Da un nombre accesible a los iconos interactivos.
- Redacta la interfaz en español de Chile. Muestra el error donde se inició la acción y ofrece una salida concreta, como Reintentar o Iniciar sesión.
- Usa datos de prueba locales. Avisa antes de cambiar reglas de Firebase. Si propones alternativas, presenta hasta dos, explica sus ventajas y desventajas y recomienda una.
