# Keep High — Metodología de trabajo

La unidad de avance es una **prueba jugable que responde una pregunta**. No hace falta que cada sesión termine con una mecánica lista: también es avance descubrir por qué algo no funciona y dejar una prueba concreta para la próxima vez.

## Antes de empezar: elegir una pregunta

Tomar el hito actual del [plan del prototipo](02-prototype-plan.md) y elegir **una sola pregunta abierta**. Escribir qué haría el jugador para ponerla a prueba y qué tendría que observar para darla por respondida. Si hacen falta varias mecánicas nuevas a la vez, achicar la prueba.

**Ejemplo para H0 (agua):** «¿Puedo reconocer un pozón desde la corriente y entrar remando?». Desde el mismo punto de partida, primero dejo derivar el kayak sin tocar nada; después reinicio e intento entrar al pozón. Espero poder identificar el agua lenta *antes* de entrar y sentir que el bote pierde velocidad gradualmente. No necesito rocas, vuelcos ni arte final para averiguarlo.

## Durante la sesión: construir, jugar, ajustar

1. Construir la versión más chica que permita hacer la prueba en Godot. Usar formas simples mientras el arte no sea parte de la pregunta.
2. Jugar desde una condición que se pueda repetir. Separar **lo observado** («el kayak se detiene apenas cruza el borde») de **la explicación tentativa** («quizás aplicamos la velocidad del agua de golpe»).
3. Cambiar una cosa relevante por vez y repetir la maniobra. Si el cambio mejora la entrada al pozón, probar también la deriva sin remar: una mejora local no debería romper lo que ya funcionaba.
4. Si aparece una idea para otro hito, anotarla en una línea en el plan y volver a la pregunta. Si la prueba sale mal, no hace falta salvar la implementación: conservar el aprendizaje importa más que conservar ese código.

## Al cerrar: dejar un punto de regreso

Dejar una nota corta bajo el hito correspondiente en el [plan del prototipo](02-prototype-plan.md). Esta plantilla alcanza, incluso si hubo que cortar a mitad de camino:

> **Fecha / hito:** …  
> **Qué probé y cómo repetirlo:** …  
> **Qué observé:** …  
> **Decisión y próxima acción:** conservar / ajustar / descartar / todavía no probado. Al volver, empezar por …

Guardar en Git los cambios que componen una misma prueba, con un mensaje que indique qué cambió. Antes de cerrar un hito, abrir la escena desde el proyecto y repetir tanto la maniobra nueva como las anteriores que pueda haber afectado. Una escena que arranca verifica que el código corre; no verifica que la corriente se pueda leer. Para eso hay que jugar.

## Cuándo avanzar de hito

Avanzar cuando se pueda mostrar el comportamiento buscado y explicar cómo comprobarlo. Si la duda es de **legibilidad** y quien diseñó la escena ya conoce la respuesta, pedirle a otra persona que elija una línea sin explicarle por dónde ir. Registrar qué hizo antes de contarle la intención. No hace falta organizar un playtest externo para cada ajuste.

## Dónde vive cada cosa

- [01 — Visión](01-first-impressions.md): qué juego queremos hacer. Cambiarlo cuando cambie la intención del juego, no al retocar un parámetro.
- [02 — Plan del prototipo](02-prototype-plan.md): alcance del sandbox, hito actual, pruebas y decisiones de diseño. Si hay una diferencia de alcance con la visión general, para el sandbox manda este plan.
- **03 — Metodología** (este documento): cómo elegimos, probamos y cerramos el trabajo. Revisarlo después de H0: conservar lo que ayudó a retomar el proyecto y simplificar lo que solo generó trámite.
