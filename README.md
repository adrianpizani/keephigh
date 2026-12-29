# Keep High

Prototipo de kayak de aguas blancas en Godot 4. El primer hito es poder leer la corriente y entrar remando a un pozón. Con **F5**, girá la proa con **← / →**. El giro sigue un poco al soltar, así que cuesta dejarlo exacto; el kayakista barre con la pala del lado contrario. Mantené **↑** para remar hacia donde apunta. Al mantener **↑**, el primer segundo acelera despacio; después la remada llega a un pico y, si seguís, a los 4 o 5 segundos la velocidad baja. Al soltar **↑**, el impulso se disipa y volvés a derivar con la corriente. Si no remás ni girás, el casco se acomoda al flujo; si una punta queda sujeta por un eddy, una roca o la costa, la otra se pliega sobre la corriente. **↓** no tiene acción.

**E** abre el estudio del kayak, con el mismo modelo y las mismas animaciones, para mirar el personaje de cerca.

Las vetas del agua se mueven con la misma corriente que lleva al bote: finas y rápidas en el canal, pocas y casi quietas junto a las orillas calmas y hacia arriba en los eddies.

Las mismas marcas se juntan en el borde de cada eddy y de cada estela de roca: esa es la *eddyline*. La espuma blanca viaja con el agua: se junta en esas líneas, en las almohadas, en los huecos y en las olas que rompen, más cuanto más fuerte es la corriente, y en agua suave aparece suelta. De a poco va a reemplazar a las marcas claras. La corriente profunda sin obstáculos queda oscura y casi sin marcas: es la lengua que conviene seguir. No hay flechas ni una ruta marcada. **Q** cambia el caudal relativo.

Desde el inicio hay una S antes de la bahía chica. Probá una pasada a la deriva y otra cortando la segunda curva con la remada: sin gobierno podés quedar en un reparo. Tras la S, la bahía queda **arriba a la derecha en pantalla (margen izquierda mirando río abajo)**. Para probar su eddy, entrá remando más allá de la línea de marcas y soltá **↑**. Respecto de la orilla deberías derivar lentamente río arriba. Al remar de vuelta al centro recuperás la corriente principal.

Después de la bahía hay cuatro curvas. Las dos primeras son cerradas (80°) y las dos últimas, abiertas (50°). En todas la corriente sigue derecho, choca con la margen de afuera y va pegada a ella; al salir vuelve de a poco al medio. La cámara conserva la misma orientación.

Entrá en el agua calma del interior de la primera curva y soltá **↑**: el retorno puede enganchar el kayak, y podés salir remando al canal. En el interior de la tercera, lejos de las estelas de roca, el agua apenas baja pero no da la vuelta.

### Prueba: reparo detrás de las rocas

Hay rocas facetadas y redondeadas en todo el río, algunas de a dos; ninguna tapa la franja profunda. Las posiciones después de la bahía son aleatorias con semilla fija para repetir la prueba. Las piedras chicas de las orillas son sólo dibujo. Compará una piedra aislada de la S con el par que aparece justo después de la bahía, en la margen izquierda mirando río abajo: en este modelo el reparo de la aislada se abre y el del par se afina. Cada estela nace en la cara aguas abajo: es un reparo, no un remolino circular. Remá hasta pasar el borde marcado y soltá **↑** para probar el retorno; al salir por un lateral volvés a bajar. El bloque grande del canal, antes de la bahía, desvía la vena y deja la misma clase de estela. No hay vuelcos ni giro automático.

El borde de cada estela que mira a la costa sigue el contorno de esa margen. Probá entrar dos veces al reparo del bloque costero: primero cerca de la roca, sin tocarla, y después cerca del extremo aguas abajo. En esa segunda entrada la *eddyline* ofrece más resistencia al cruce; no hace falta cambiar los controles y la salida no recibe ese freno.

### Prueba: almohada y slide

**G** recorre once largadas: tres rocas de costa de las que salen otras más chicas, el tren de olas, la gran roca de costa, la costa rocosa, una roca bien sumergida, una apenas tapada, el escalón con muchas rocas, la cara ancha y la diagonal. En estas dos últimas: de frente, el agua rebota contra la cara ancha: frena al bote y lo abre hacia el lado más cercano. En la diagonal resbala y lo lleva por el costado, más rápido: ahí se ve el slide, agua lisa y transparente montada sobre la roca. Las demás rocas tienen formas distintas (anchas, diagonales, en cuña, redondas y largas): cada una frena, desvía o acompaña según la cara que recibe el agua.

### Prueba: desnivel

El río baja en escalones de 10 cm o menos: son once medialunas de borde quebrado, con brazos que bajan por las costas; en las curvas, el más largo va por la margen de afuera. La separación es despareja. No cambian la corriente; la encauzan las rocas que tienen encima. Una que sobresale parte el escalón y arma un chorro a cada lado; una al ras deja pasar el agua, y al kayak, por encima, y atrás arma un hueco con espuma que frena. Entre dos rocas vecinas queda una bajada: una lengua de agua lisa y más oscura. **H** te deja antes de cada uno.

### Fondo y profundidad

El agua se dibuja de un solo tono. La profundidad sigue calculada: junto a las orillas la corriente va más lenta que en el canal. La parte hundida de cada roca se ve a través del agua; `water_clarity`, en el inspector de `RiverView`, dice cuánto: de 0, opaca, a 1, la más clara.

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
- [Hacia la beta: orden de trabajo, rendimiento y lo que queda para después](docs/07-roadmap.md)
- [Metodología de trabajo](docs/03-methods.md)
- [Modelo del río](docs/04-river-model.md).
- [Personaje y kayak: instancias, animaciones y pauta para sumarlas](docs/06-character.md). Desde el laboratorio, **E** abre el estudio del kayak. **Z** cambia el zoom, **X** baja el ritmo, **G** gira el conjunto, **N** fija cada instancia para revisarla, **R** reinicia y **E** vuelve al río.
