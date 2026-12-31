# Keep High — Personaje y kayak

Documento de trabajo para el modelo visible del kayakista, sus instancias y las animaciones que disparan. El río sigue en [04 — Modelo del río](04-river-model.md). Acá se decide cómo se ve el conjunto, qué piezas se mueven y qué hace falta en cada situación.

## Enfoque elegido

El juego sigue siendo **2D isométrico**. El kayak y el kayakista son un **modelo 3D** hecho en Blender, con esqueleto y animaciones, que se ve con la misma proyección del río. Así un solo modelo sirve para cualquier rumbo y cada movimiento se anima una vez. Otros objetos podrán seguir el mismo camino.

Las piezas dibujadas y el esqueleto 2D quedan descartados como aspecto final.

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
| Casco, bañera, manijas, asiento y cubrebañeras | Siguen el rumbo de la física. No tienen hueso propio: el vuelco los gira desde el juego |
| Manos | Controles `ManoL` y `ManoR`: son lo que se anima. Cierran sobre el mango |
| Pala y brazos | Siguen a las manos solos. `CodoL` y `CodoR` marcan hacia dónde apunta cada codo |
| Todo el cuerpo y la pala | Control `Root`, en el asiento. Se mueve respecto del casco al cantear y al apoyar |
| Torso | Control `Torso`. Gira desde la cadera; chaleco y cuello van con él |
| Cabeza | Control `Head`: cabeza, casco y correa. Mira al frente al remar y hacia la hoja en el barrido |
| Chaqueta | Una sola malla que se dobla en hombros y codos |
| Piernas | `MusloL/R` y `PiernaL/R`, con la bota. Sentado quedan escondidas en el casco; se ven al salir y nadar |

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
| `apoyo_izquierda` | **A** y **Espacio** | `ApoyoIzquierdo`, bucle | En juego |
| `apoyo_derecha` | **D** y **Espacio** | `ApoyoDerecho`, bucle | En juego |
| `apoyo_alto_izquierda` | **A** y **F** | `ApoyoAltoIzquierdo`, bucle | En juego |
| `apoyo_alto_derecha` | **D** y **F** | `ApoyoAltoDerecho`, bucle | En juego |
| `desequilibrio` | El agua lo inclina bastante y no está apoyando | `Desequilibrio`, sigue la inclinación | En juego |
| `vuelco_izquierda`, `vuelco_derecha` | Se pierde el equilibrio | `VuelcoIzquierdo/Derecho`, una vez | En juego |
| `volcado` | Casco boca abajo, esperando un intento | `Volcado`, bucle | En juego |
| `roll_izquierda`, `roll_derecha` | El roll sale, por ese lado | `RollIzquierdo/Derecho`, una vez | En juego |
| `roll_fallido_izquierda`, `roll_fallido_derecha` | El roll falla | `RollFallidoIzquierdo/Derecho`, una vez | En juego |
| `saliendo` | Se agotan los intentos | `Salida`, una vez | En juego |
| `nadando` | Ya está fuera del bote | `Nado`, bucle | En juego |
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

### Canteando

El canteo **no es una instancia**: es una pose que se suma a la que esté sonando. Así se puede cantear y remar, cantear y girar o cantear y apoyar, sin una animación para cada mezcla. Levantar la proa irá igual, y podrá sumarse al canteo.

- **El bote** se inclina hasta 25°. Lo decide la física: `edge` y `EDGE_ANGLE`, en `river_hull.gd`.
- **El cuerpo** queda casi derecho, con el peso sobre el canto. Son las acciones `CanteoIzquierdo` y `CanteoDerecho`. De ellas sólo cuentan `Root` y `Head` (`EDGE_BONES`, en `craft_animations.gd`), y sólo el primer cuadro. En Blender el casco no se inclina, así que ahí el cuerpo se ve torcido hacia el lado contrario.
- **La pala** sigue con lo suyo. Hay dos apoyos, y en los dos la hoja de ese lado queda sobre el agua. En el **bajo**, los codos van arriba del mango. En el **alto**, el más usado en el río, van abajo: el cuerpo cuelga de la pala, con la otra mano a la altura del mentón. Mientras apoya, no rema.

Teclas: **A** y **D** cantean; con **Espacio** hace además el apoyo bajo y con **F**, el alto. Salvan de volcar ([Equilibrio y energía](#equilibrio-y-energía)). El canto también cambia el giro; falta que cambie el agarre.

### Girando

El kayakista barre de costado para cambiar el rumbo sin avanzar. La hoja trabaja del lado **contrario** al giro: para llevar la proa a la izquierda, barre la derecha.

- La hoja entra junto a la proa, se abre en semicírculo y sale antes de la popa. El mango va más bajo que en la remada.
- El torso empieza girado hacia adelante y termina mirando la hoja.
- La otra hoja queda en el aire. La recuperación vuelve hacia adelante por arriba del agua.

Un ciclo dura 1,5 s y se repite mientras se mantiene la tecla. Corre con su propio tiempo: el giro de la física sigue siendo continuo, no por paladas. Con **↑** y **← / →** juntas se ve la remada; una remada abierta que avance y gire a la vez queda para más adelante.

**Apoyando no se gira** (Adrian, 31 dic 2026): la pala está sosteniendo el bote. Queda para una remada pivote, que todavía no existe.

**El canto cambia el giro.** Sin cantear gira un poco más lento que antes; canteando hacia adentro del giro (**A** con **←**, **D** con **→**), más rápido; hacia afuera, más lento (`TURN_FLAT`, `TURN_CARVED` y `TURN_CROSSED`, `river_hull.gd`). Es el mismo canto que pide entrar o salir de un eddy. Falta que Adrian lo pruebe.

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

### Volcando y haciendo el roll

**En el río** lo disparan las reglas de [Equilibrio y energía](#equilibrio-y-energía). **V** fuerza un vuelco, para probar. **En el estudio** (**E**) se recorre a mano:

| Tecla | Cuándo | Qué hace |
|-------|--------|----------|
| **V** | Navegando | Desequilibrio de 3 s y vuelco. Cae una vez para cada lado |
| **V** | Boca abajo | Roll logrado |
| **B** | Boca abajo | Roll fallido: vuelve a quedar boca abajo |
| **M** | Boca abajo | Suelta el bote y nada |
| **V** | Nadando | Vuelve al bote |

- **Desequilibrio:** el bote se bambolea cada vez más, el cuerpo compensa y la pala hace de balancín.
- **Vuelco:** el cuerpo resiste un instante, cae y arrastra al bote.
- **Boca abajo:** casco al aire y kayakista colgando, que se adivina bajo el agua.
- **Roll:** arma la pala junto a la superficie, barre, la cadera endereza el bote y la cabeza sale última. Sale por el lado contrario al que cayó.
- **Roll fallido:** el error clásico, levantar la cabeza antes que el bote. Casi sale y se vuelve a caer.

**Cómo está hecho.** El giro del casco lo da el juego, no Blender: los momentos, sus tiempos y las curvas de giro están en `craft_capsize.gd`. Las animaciones se armaron con esas mismas curvas para que la pala trabaje en la superficie. Si cambia una curva, hay que rehacer la animación; si cambia sólo la duración, no. En Blender el casco no gira, así que ahí el cuerpo se ve torcido.

Mientras está volcado o nadando, el kayak no obedece ninguna orden y lo lleva la corriente.


### Nadando

El kayakista se encoge bajo el bote, se empuja y sale al lado. Nada de espaldas, con los pies adelante, pateando y con la pala en las manos. El bote queda volcado.

**En el río cada uno flota por su lado** (`craft_swimmer.gd`): el bote queda volcado y sigue la corriente; el nadador choca con las rocas y se maneja con las flechas, hacia ese lado de la pantalla. La pala queda en la mano: no se pierde. Al llegar a una orilla, o a una roca de costa, le traen el bote y sigue desde ahí. Cuanto más lejos quedó, más tarda.

**Falta:** el compañero. Hoy el bote se apaga donde estaba y aparece en la costa. También salir caminando y elegir dónde se ubica el grupo antes de un rápido.

### Equilibrio y energía

Primera versión, para conectar las partes y jugar. **Todos los números están juntos al principio de `craft_balance.gd`** y falta afinarlos.

**Qué lo desequilibra.** El agua pide una inclinación y el bote va hacia ella con un poco de demora. Al llegar al límite, vuelca.

| Qué | Cómo |
|-----|------|
| Canteo contra la corriente | Cantear hacia donde viene el agua desequilibra siempre, aunque nada más lo esté volcando: el agua se empieza a montar en el bote (Adrian). Cuanto más de costado, más rápido. Si se sostiene, vuelca; si se afloja, el agua se va |
| Corriente de costado | Cae **hacia el lado de donde viene el agua**. La misma regla sirve para cruzar una eddyline, quedar contra una roca y entrar en una rompiente: se cantea río abajo, o hacia la roca |
| Olas | Cae hacia el lado más bajo. De frente casi no molesta; de costado vuelca |
| Huecos | Lo ponen de costado y lo vuelcan río arriba. A la deriva y sin hacer nada vuelcan los grandes y los medianos; los chicos, sólo si se cantea mal. En los grandes cantear no alcanza: hace falta el apoyo alto |
| Almohadas | El agua amontonada levanta el lado de la roca y lo vuelca hacia la corriente. Entrando de punta, menos |
| Agua pareja y escalones mínimos | Nada, ni de costado |

**Dónde queda «río arriba».** Es el lado de donde viene el agua que toca al bote, no siempre el de la naciente: al entrar a un remanso, la que golpea es la del remanso, y se cantea hacia adentro del giro. Con el bote derecho y a la misma velocidad que el agua, cantear casi no molesta, para ningún lado.

**Qué lo salva.** Cantear hacia el lado **contrario** al que cae, o apoyar del **mismo** lado al que cae. El apoyo alto salva más y cansa más. Cantear mal empeora. Con poca energía, todo sirve menos.

**Sobre la espuma el apoyo va al revés** (Adrian): la pala se apoya en ella, con el canto de la corriente levantado. En una **almohada**, hacia la roca; en un **hueco**, río abajo. Se suma al canteo, y el alto es lo que mejor los pasa: en un hueco el bajo casi no agrega nada. Hacia la corriente no hay de dónde agarrarse, y vuelca.

**Energía.** La gastan los apoyos, cada roll, estar boca abajo y nadar, sobre todo adentro de un hueco. Se recupera en agua quieta; a la deriva, apenas. Remar no la gasta, pero mientras se rema no se recupera.

**Roll.** Una marca va y viene: **Espacio** cuando pasa por el verde. El verde se angosta con el cansancio y en agua revuelta. Son tres intentos; después, o con **M**, se suelta el bote.

**Sin energía no se muere:** el grupo lo saca y vuelve al último remanso donde descansó, o al último lugar donde le trajeron el bote.

La barra de inestabilidad (`craft_meter.gd`) está siempre a la vista mientras se navega. Cuando hace falta, un aviso dice para qué lado cae, por qué y qué tecla lo salva, que aparece grande de ese lado. Sale apenas el agua empieza a empujar, antes de que el bote se incline. Queda un rato después de salvarse, y si vuelca, la causa sigue escrita mientras está boca abajo. Es una ayuda para esta etapa: con el tiempo debería alcanzar con mirar el bote.

`tests/balance.gd` revisa que cada parte haga lo suyo, sin fijar los números. Las pruebas que miden el agua apagan el equilibrio con `steady`.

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
3. **Poner claves a los mismos controles** que las demás: `ManoL`, `ManoR`, `Torso`, `Head`, `Root`, `Paddle` (cuánto gira la pala sobre su mango), `CodoL`, `CodoR`, `MusloL/R` y `PiernaL/R`. Si una suma otro control, las otras también necesitan una clave en él; el exportador avisa cuál falta.
4. **Bajarla a una pista NLA** (botón *Push Down* del editor de acciones). Solo se exportan las acciones con pista, así los borradores quedan afuera.
5. **Exportar.**
6. **Agregar la línea** en `craft_animations.gd`: animación, segundos de mezcla y, si sigue un ritmo de la física, qué variable lo marca.
7. **Mirarla en el estudio** (**E**, y **N** para fijar cada instancia; las del vuelco, con **V**).
8. **Dispararla desde la física**: asignar `instance` en `river_hull.gd` cuando se cumpla la condición.
9. Jugarla, correr las pruebas y pasar la fila a «en juego».

Se puede parar en el paso 7: la animación queda lista aunque la física todavía no exista.

Las que ocurren **una sola vez**, como el roll, llevan `"once": true` en la tabla y siguen un ritmo de la física: es ella la que sabe cuándo terminan y qué viene después. Las del vuelco usan `capsize_phase`.

### Exportar

Con `craft_v2.blend` guardado, desde la raíz del repo:

```bash
blender -b game/assets/craft/craft_v2.blend -P tools/export_craft.py
```

Al volver a Godot, el modelo se reimporta solo.

### Seguir un ritmo de la física

`Remada` no corre con su propio reloj: `stroke_phase` da una vuelta por ciclo y la animación queda en ese punto. La primera mitad es la palada izquierda y la segunda, la derecha. Por eso acelera en el pico y baja en el crucero sin exportar nada de nuevo. Si más adelante cada palada empuja por separado, el impulso puede salir de esa misma fase y va a coincidir con la hoja en el agua.

### Comprobar

`tests/craft_model.gd` revisa que cada instancia de la tabla tenga su animación, que el casco dibujado coincida con las puntas de la física, que se pase de remada a deriva al soltar, y que cada giro barra con la hoja de afuera. También recorre el vuelco, el roll y el nado para los dos lados: qué animación suena, si la cabeza está afuera o bajo el agua, y que no se reme. Todas tienen que estar en bucle, salvo las marcadas `once`.

## Pasos a seguir

1. ~~Modelo sentado con esqueleto, visible en el río con su remada y su deriva.~~
2. Jugar la remada y la deriva en el río. ¿Se distinguen a la escala del laboratorio?
3. ~~Giro con barrido.~~ Las animaciones nuevas esperan hasta el vuelco; antes van las [etapas de física](02-prototype-plan.md#física-del-bote-etapas-hasta-el-vuelco).
4. ~~Modelo refinado: bote y kayakista según las referencias, con la cabeza en su hueso.~~
5. ~~Canteo, apoyos, vuelco y roll.~~ En juego con números iniciales; falta afinarlos.
6. ~~Piernas y nado.~~ En juego; falta el compañero que trae el bote.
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
