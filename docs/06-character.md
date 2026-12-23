# Keep High — Personaje y kayak

Documento de trabajo para el modelo visible del kayakista, sus instancias y las animaciones que disparan. El río sigue en [04 — Modelo del río](04-river-model.md). Acá se decide cómo se ve el conjunto, qué piezas se mueven y qué hace falta en cada situación.

## Enfoque elegido

El juego sigue siendo **2D isométrico**. El kayak y el kayakista son un **modelo 3D** hecho en Blender, con esqueleto y animaciones, que se ve con la misma proyección del río. Así un solo modelo sirve para cualquier rumbo y cada movimiento se anima una vez. Otros objetos podrán seguir el mismo camino.

Las piezas dibujadas y el esqueleto 2D quedan descartados como aspecto final. El dibujo con polígonos de `river_craft.gd` se conserva solo para la vista previa en el editor.

Tres partes, cada una con una sola tarea:

| Parte | Dónde | Qué decide |
|-------|-------|------------|
| Física | `river_hull.gd` | Cómo se mueve el casco y **en qué instancia** está el personaje |
| Tabla | `craft_animations.gd` | **Qué animación** corresponde a cada instancia, con qué mezcla y a qué ritmo |
| Modelo | `craft_model.gd` | **Mostrarla**. Lee la pose y la instancia; no mueve el bote |

La animación nunca empuja al bote. Si un movimiento tiene que cambiar la velocidad o el rumbo, ese efecto va en la física.

### Piezas del modelo

Fuente: `game/assets/craft/craft_v2.blend`. El juego usa `craft.glb`, exportado desde ese archivo. `craft.blend` es el modelo anterior y queda solo como referencia: exportarlo reemplazaría al nuevo.

| Pieza | Cómo se mueve hoy |
|-------|-------------------|
| Casco, bañera, manijas, asiento y cubrebañeras | Siguen el rumbo de la física. No tienen hueso propio |
| Manos | Controles `ManoL` y `ManoR`: son lo que se anima. Cierran sobre el mango |
| Pala y brazos | Siguen a las manos solos. `CodoL` y `CodoR` marcan hacia dónde apunta cada codo |
| Torso | Control `Torso`. Gira desde la cadera; chaleco y cuello van con él |
| Cabeza | Control `Head`: cabeza, casco y correa. Mira al frente al remar y hacia la hoja en el barrido |
| Chaqueta | Una sola malla que se dobla en hombros y codos |
| Piernas | No existen. Harán falta para el nado y la costa |

**Forma.** El bote sigue el contorno y el perfil de `docs/reference/boat_upper.jpg` y `boat_lateral.jpeg`: el largo es 4,1 veces el ancho. El kayakista sigue el estilo de `paddler-iso.png`: suave, ilustrado, sin rasgos en la cara.

**Escala.** El largo del bote (2,39 en Blender) equivale a uno real de unos 2,7 m, y el kayakista y la pala (1,73, unos 1,95 m) están hechos a esa medida. `PADDLER_SCALE` en `craft_model.gd` permite agrandar al kayakista sin volver a exportar. El largo del casco no se toca, porque es el de la física.

## Instancias

Cada instancia es una situación del personaje. Cambia qué piezas se ven, qué se mueve y qué lee el jugador. Hay **una sola activa por vez**, y siempre la elige la física.

### Catálogo

Estado: **en juego**, **física lista** (el río ya produce la situación, falta la animación) o **pendiente** (faltan las dos). Los nombres y disparadores de lo que no está en juego son una propuesta.

| Instancia | Qué la dispara | Animación | Estado |
|-----------|----------------|-----------|--------|
| `deriva` | No se mantiene ↑ | `Deriva`, bucle | En juego |
| `remando` | Se mantiene ↑ | `Remada`, bucle, al ritmo de `stroke_phase` | En juego |
| `girando_izquierda` | ← sin ↑, y mientras el casco conserva ese giro | `BarridoDerecho`, bucle | En juego |
| `girando_derecha` | → sin ↑, y mientras el casco conserva ese giro | `BarridoIzquierdo`, bucle | En juego |
| `plegado` | Una punta queda retenida y la corriente arrastra la otra | `Pliegue`, según qué punta | Física lista: `fold_on_hold` |
| `golpe` | El casco toca una roca | `Golpe`, una vez | Física lista: `resolve_rocks` |
| `apoyo` | El bote se inclina sin llegar a volcar | `Apoyo`, hacia cada lado | Pendiente: inclinación |
| `volcando` | Se pierde el equilibrio | `Vuelco`, una vez | Pendiente: vuelco |
| `volcado` | Casco boca abajo, esperando un intento | `Volcado`, bucle | Pendiente: vuelco |
| `roll` | El jugador intenta el roll | `Roll` si sale, `RollFallido` si no | Pendiente: roll |
| `nadando` | Se agotan los intentos | `Nado`, bucle | Pendiente: fuera del bote |
| `caminando` | El personaje está en la costa | `Caminata`, bucle | Pendiente: costa |

Cuando se cumplan dos a la vez, gana la que menos control deja al jugador: nado, vuelco y roll, golpe, apoyo, remada, giro, pliegue, deriva. Por ejemplo, si el bote toca una roca mientras se rema, se ve el golpe y después vuelve la remada.

Las secciones que siguen describen qué tiene que leerse en cada situación.

### Remando

El kayakista está sentado y avanza hacia donde apunta la proa.

Movimientos posibles:

- Palada hacia adelante, con arranque lento, pico y bajada si se sostiene.
- Recuperación de la pala entre paladas.
- Giro del torso hacia el lado de la palada.
- Brazos que acompañan el mango.
- Más adelante: palada de corrección lateral, barrido y apoyo.

Qué necesitamos:

- Piezas del kayakista sentado, con la pala en las manos.
- Una pose de reposo y un ciclo corto de palada.
- Que la animación siga el ritmo de la remada actual: primer segundo lento, pico, y bajada a los 4 o 5 segundos.
- Que el rumbo del casco y la pose del torso puedan diferir, para leer hacia dónde mira el cuerpo.

Ejemplo: mantener **↑**. El torso gira un poco, un brazo empuja, el otro tira, y la pala pasa de un lado al otro. Al soltar, vuelve a la pose de deriva.

### Girando

El kayakista barre de costado para cambiar el rumbo sin avanzar. La hoja trabaja del lado **contrario** al giro: para llevar la proa a la izquierda, barre la derecha.

- La hoja entra junto a la proa, se abre en semicírculo y sale antes de la popa. El mango va más bajo que en la remada.
- El torso empieza girado hacia adelante y termina mirando la hoja.
- La otra hoja queda en el aire. La recuperación vuelve hacia adelante por arriba del agua.

Un ciclo dura 1,5 s y se repite mientras se mantiene la tecla. Corre con su propio tiempo: el giro de la física sigue siendo continuo, no por paladas. Con **↑** y **← / →** juntas se ve la remada; una remada abierta que avance y gire a la vez queda para más adelante.

Ejemplo: mantener **←**. La hoja derecha dibuja el arco y la proa va a la izquierda. Al soltar, el barrido acompaña lo que queda de giro y vuelve la deriva.

### A la deriva

No se rema. El bote sigue la corriente, se alinea despacio y puede plegarse si una punta queda retenida.

Movimientos posibles:

- Pose de espera, pala cruzada o apoyada.
- Pequeño balanceo con el agua.
- Torso que acompaña el giro del casco, sin anticipar una palada.
- Inclinación leve cuando el bote queda de costado.
- Reacción al pliegue: el cuerpo sigue al casco mientras una punta queda sujeta.

Qué necesitamos:

- Pose de deriva distinta de la pose de remada.
- Transición corta al soltar la remada.
- Que el balanceo no tape la lectura de la corriente.
- Más adelante, una pose de apoyo cuando el bote va de costado junto a una roca o una orilla.

Ejemplo: girar de costado, soltar y no remar. El kayakista queda en espera, el casco conserva el rumbo un instante y después la corriente lo acomoda. El cuerpo no debería seguir remando solo.

### Haciendo el roll

El bote vuelca. Hay una ventana para intentar el roll, con pocos intentos. El roll todavía no está implementado; esta instancia deja preparado qué tendrá que verse.

Movimientos posibles:

- Vuelco hacia un lado, casco boca abajo.
- Preparación: torso hacia adelante, pala cerca de la superficie.
- Barrido de la pala.
- Cadera y torso que vuelven a enderezar el bote.
- Cabeza que sale al final del roll.
- Fallo: el bote queda volcado y se puede intentar de nuevo.
- Tras agotar los intentos, paso a nado.

Qué necesitamos:

- Pose del casco volcado.
- Piezas del torso, los brazos, la pala y la cabeza, porque acá la cabeza sí se mueve.
- Una secuencia legible: preparación, barrido, enderezado.
- Señal clara de intento, éxito y fallo.
- Relación con el cansancio y con el agua más difícil, cuando esas reglas existan.

Ejemplo: el bote vuelca junto a una roca. El jugador ve el casco boca abajo, arma el roll, barre con la pala y, si sale, la cabeza y el torso vuelven arriba. Si falla, queda un intento menos.

### Nadando

Después de un vuelco sin recuperación, el kayakista sale del bote. El nado activo y el rescate quedan para más adelante; igual conviene definir la instancia para no dibujar un personaje que solo sirva sentado.

Movimientos posibles:

- Salida del bote.
- Nado boca arriba o de avance, con la cabeza visible.
- Un brazo sostiene la pala o el bote.
- Piernas que patean.
- El bote vacío deriva aparte, volcado o lleno de agua.

Qué necesitamos:

- Piezas de cabeza, torso, brazos y piernas fuera de la bañera.
- Pose de nado distinta de la de caminata.
- El bote como objeto separado mientras el personaje nada.
- Más adelante, recoger el bote o llegar a la orilla.

Ejemplo: fallan los rolls. El kayakista aparece junto al bote, nada hacia la orilla y el casco vacío sigue la corriente.

### Caminando por la costa

El personaje está fuera del agua, sobre la orilla. Sirve para llegar al agua, salir, o más adelante portear. El porteo no entra en el sandbox actual; la caminata igual forma parte del modelo completo.

Movimientos posibles:

- Caminar por la orilla.
- Girar en el lugar.
- Llevar el bote o la pala.
- Entrar al agua y sentarse.
- Salir del agua y ponerse de pie.

Qué necesitamos:

- Piezas de pie: cabeza, torso, brazos, piernas.
- Ciclo corto de caminata.
- Transición entre caminar, entrar al bote y salir de él.
- Que el bote pueda quedar apoyado en la orilla.

Ejemplo: el personaje camina por la costa con la pala, deja el bote junto al agua, se sienta y pasa a la pose de deriva.

## Pauta para las animaciones

### Corregir una existente

1. Abrir `craft_v2.blend`, elegir `Kayakista` y pasar a modo Pose.
2. En el editor de acciones, elegir la acción, por ejemplo `Remada-loop`.
3. Mover `ManoL`, `ManoR`, `Torso` y `Head`. Mantener la distancia entre las manos: si cambia, la mano izquierda resbala por el mango.
4. En un bucle, el primer cuadro y el último tienen que ser iguales.
5. Guardar y exportar (ver abajo). No hace falta tocar código.

### Agregar una nueva

1. **Escribir la fila** en el catálogo: qué la dispara y qué tiene que leer el jugador.
2. **Crear la acción** en Blender. Nombre en castellano, con `-loop` si se repite: `Volcado-loop`, `Golpe`. Godot quita ese sufijo.
3. **Poner claves a los mismos controles** que las demás: `ManoL`, `ManoR`, `Torso` y `Head`. Si una suma otro control, las otras también necesitan una clave en él; el exportador avisa cuál falta.
4. **Bajarla a una pista NLA** (botón *Push Down* del editor de acciones). Solo se exportan las acciones con pista, así los borradores quedan afuera.
5. **Exportar.**
6. **Agregar la línea** en `craft_animations.gd`: animación, segundos de mezcla y, si sigue un ritmo de la física, qué variable lo marca.
7. **Mirarla en el estudio** (**E**, y **N** para fijar cada instancia).
8. **Dispararla desde la física**: asignar `instance` en `river_hull.gd` cuando se cumpla la condición.
9. Jugarla, correr las pruebas y pasar la fila a «en juego».

Se puede parar en el paso 7: la animación queda lista aunque la física todavía no exista.

Las animaciones que ocurren una sola vez, como el golpe o el roll, van a necesitar además que la física sepa cuándo terminan. Eso se resuelve con la primera que se agregue.

### Exportar

Con `craft_v2.blend` guardado, desde la raíz del repo:

```bash
blender -b game/assets/craft/craft_v2.blend -P tools/export_craft.py
```

Al volver a Godot, el modelo se reimporta solo.

### Seguir un ritmo de la física

`Remada` no corre con su propio reloj: `stroke_phase` da una vuelta por ciclo y la animación queda en ese punto. La primera mitad es la palada izquierda y la segunda, la derecha. Por eso acelera en el pico y baja en el crucero sin exportar nada de nuevo. Si más adelante cada palada empuja por separado, el impulso puede salir de esa misma fase y va a coincidir con la hoja en el agua.

### Comprobar

`tests/craft_model.gd` revisa que cada instancia de la tabla tenga su animación, que el casco dibujado coincida con las puntas de la física, que se pase de remada a deriva al soltar, y que cada giro barra con la hoja de afuera. Por ahora exige que todas estén en bucle; la primera animación de una sola vez va a necesitar cambiar eso.

## Pasos a seguir

1. ~~Modelo sentado con esqueleto, visible en el río con su remada y su deriva.~~
2. Jugar la remada y la deriva en el río. ¿Se distinguen a la escala del laboratorio?
3. ~~Giro con barrido.~~ Las animaciones nuevas esperan hasta el vuelco; antes van las [etapas de física](02-prototype-plan.md#física-del-bote-etapas-hasta-el-vuelco).
4. ~~Modelo refinado: bote y kayakista según las referencias, con la cabeza en su hueso.~~
5. Cuando exista la inclinación, sumar el apoyo; después, el vuelco y el roll.
6. Cuando entre el nado, separar el bote del personaje y sumar piernas.
7. Cuando haga falta la costa, agregar la caminata y las transiciones de entrada y salida.

## Ejemplos de lectura

- **Remando hacia la orilla:** se ve la palada, el torso gira y el casco avanza hacia la proa.
- **Deriva de costado:** no hay palada. El cuerpo espera, y el casco se acomoda despacio.
- **Punta retenida:** el casco se pliega. El kayakista sigue sentado y acompaña el giro.
- **Roll logrado:** el bote pasa de volcado a derecho, y la cabeza sale al final.
- **Nado:** el personaje y el bote se separan.
- **Costa:** las piernas se ven, y el bote puede quedar apoyado.

## Para ir mejorando

- Silueta legible a la escala del laboratorio, también cuando el bote gira.
- Pala que se lea de los dos lados, sin tapar del todo el torso.
- Diferencia clara entre remar, derivar, volcar, nadar y caminar.
- Manos que sigan el mango cuando los brazos cambian de ángulo.
- Inclinación del casco cuando el bote se apoya o se vuelca.
- Cabeza visible cuando mira, rueda o nada.
- Salpicadura breve en la hoja que entra al agua, sin cambiar la física.
- Colores que se distingan del agua, de la espuma y de las rocas.
- Variantes posteriores: otro casco, otro chaleco, otro bote, sin rehacer los movimientos.
- Revisar cada instancia jugando la anterior: una pose nueva no debería romper la lectura de la corriente.
