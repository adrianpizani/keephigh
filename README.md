# Keep High

Prototipo de kayak de aguas blancas en Godot 4. El primer hito es poder leer la corriente y entrar remando a un pozón. Con **F5**, girá la proa con **← / →**. El giro sigue un poco al soltar, así que cuesta dejarlo exacto; el kayakista barre con la pala del lado contrario. Mantené **↑** para remar hacia donde apunta. Al mantener **↑**, el primer segundo acelera despacio; después la remada llega a un pico y, si seguís, a los 4 o 5 segundos la velocidad baja. Al soltar **↑**, el impulso se disipa y volvés a derivar con la corriente. Si no remás ni girás, el casco se acomoda al flujo; si una punta queda sujeta por un eddy, una roca o la costa, la otra se pliega sobre la corriente. **↓** no tiene acción.

**E** abre el estudio del kayak, con el mismo modelo y las mismas animaciones, para mirar el personaje de cerca.

Los trazos blancos cortos son la primera prueba de lectura de la futura espuma. Fijate cómo se mueven respecto de una roca o de la costa: no hay flechas ni una ruta marcada. **F5 → T** coloca el kayak en la recta del bloque central, sin impulso. Dejalo derivar sin remar y mirá hacia qué lado lo lleva el agua antes de tocar la roca. **B → T → 2** muestra a la boya blanca desde la misma suelta, en el mismo río. **Q** cambia el caudal relativo en ambos modos.

Desde el inicio hay una S antes de la bahía chica. Probá una pasada a la deriva y otra cortando la segunda curva con la remada: sin gobierno podés quedar en un reparo. Tras la S, la bahía queda **arriba a la derecha en pantalla (margen izquierda mirando río abajo)**. Para probar su eddy, entrá remando hasta los trazos de espuma y soltá **↑**. Respecto de la orilla deberías derivar lentamente río arriba. Al remar de vuelta al centro recuperás la corriente principal.

Después de la bahía hay dos recodos amplios: el primero gira 80° hacia la izquierda mirando río abajo y el segundo, hacia la derecha. Cada uno tiene una recta antes de enderezarse. La cámara conserva la misma orientación en ambos, para comparar cómo se ve cada orilla.

Entrá en la terraza clara del interior del primer giro y soltá **↑**: el retorno puede enganchar el kayak, y podés salir remando al canal. En el interior del segundo giro, lejos de las estelas de roca, el agua apenas baja pero no da la vuelta. Los bajos de las curvas de salida no tienen ese reparo.

### Prueba: reparo detrás de las rocas

Hay rocas cónicas y de cima plana, también en los recodos grandes. Las nuevas posiciones son aleatorias con semilla fija para repetir la prueba. Compará una piedra aislada de la S con el par que aparece justo después de la bahía, en la margen izquierda mirando río abajo: en este modelo el reparo de la aislada se abre y el del par se afina. Cada estela nace en la cara aguas abajo: es un reparo, no un remolino circular. Remá hasta la espuma y soltá **↑** para probar el retorno; al salir por un lateral volvés a bajar. El bloque grande del canal, antes de la bahía, desvía la vena y deja la misma clase de estela. No hay vuelcos ni giro automático.

El borde de cada estela que mira a la costa sigue el contorno de esa margen. Probá entrar dos veces al reparo del bloque costero: primero cerca de la roca, sin tocarla, y después cerca del extremo aguas abajo. En esa segunda entrada la *eddyline* tiene más espuma y ofrece más resistencia al cruce; no hace falta cambiar los controles y la salida no recibe ese freno.

### Prueba: profundidad bajo la superficie

Desde ambas márgenes, el fondo baja en tres terrazas: somera, intermedia y profunda. Cada escalón tiene una cara vertical y un trazo fino y quieto en su borde superior. Estas líneas de igual profundidad (isóbatas) describen el lecho, no la corriente; las *eddylines* llevan espuma móvil en la superficie. Seguí la franja profunda, de un solo azul: cruza la S en diagonal y se ensancha en la recta larga. Las caras sumergidas de las rocas llegan hasta su terraza local. La flotación y las colisiones siguen como antes.

## Abrir el proyecto

1. Abrí Godot (versión de referencia: **4.7.2**, edición estándar; no hace falta .NET).
2. En el gestor de proyectos elegí **Importar** y seleccioná [`game/project.godot`](game/project.godot).
3. Presioná **F5**. Deberías ver «Keep High — Laboratorio del río». **F8** detiene la ejecución.

En Linux con Godot instalado por Flatpak, también podés abrir el editor desde la raíz del repo:

```bash
flatpak run --filesystem="$PWD/game" org.godotengine.Godot --editor --path "$PWD/game"
```

Godot se instala una vez en la computadora. Git guarda el proyecto y sus recursos, no el motor ni la caché `.godot/`.

## Documentación

- [Visión del juego](docs/01-first-impressions.md)
- [Plan del prototipo e hitos](docs/02-prototype-plan.md)
- [Metodología de trabajo](docs/03-methods.md)
- [Modelo del río: corriente principal y prueba de tres boyas](docs/04-river-model.md). **B** suelta las boyas y pausa el kayak. **T** alterna entre río completo y prueba corta, **V** compara con agua uniforme, **R** repite y **B** recupera el kayak.
- [Personaje y kayak: instancias, animaciones y pauta para sumarlas](docs/06-character.md). Desde el laboratorio, **E** abre el estudio del kayak. **Z** cambia el zoom, **X** baja el ritmo, **G** gira el conjunto, **N** fija cada instancia para revisarla, **R** reinicia y **E** vuelve al río.
- **1 / 2 / 3** siguen a la amarilla, blanca o rosa. **C** alterna río navegable, roca grande aislada, referencia sin reparos y bajo interior de curva aislado. En este último, con **T** en suelta corta y **1**, se puede ver a la amarilla remontar a lo largo de la costa.
