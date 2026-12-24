# Keep High — Modelo del río

## 01 · Corriente principal

**Pregunta:** si soltamos algo que flota, sin impulso propio, ¿por dónde lo lleva el agua superficial y a qué rapidez, antes de considerar rocas, reparos o espuma?

### Qué pertenece al mapa y qué pertenece al agua

- **Cauce:** determina dónde hay agua. A lo largo del tramo podemos consultar ambas márgenes, el rumbo del río y el lecho. Para nombrar las márgenes miramos río abajo.
- **Campo de corriente de base:** a cada posición sobre la superficie le corresponde un vector de velocidad respecto de la orilla. Su dirección dice hacia dónde deriva una boya; su magnitud, qué distancia recorre por segundo. Se expresa en coordenadas del mundo, no según la cámara.
- **Un campo por configuración del mapa:** la navegación y la suelta «Río navegable» consultan la misma instancia de `river_current.gd`. Primero se calcula el rumbo de la vena y su rapidez por profundidad y caudal. Sobre ese vector actúan recodos, bahía, estelas y márgenes. La deriva libre de una boya y la del kayak sin remar usan el mismo paso. La remada se suma como velocidad respecto del agua; el casco orientado y el flotante pequeño resuelven sus contactos por separado. Los ensayos aislados cambian qué elementos entran al campo, no sus reglas.
- **Presentación:** el lecho, el nivel de la superficie y lo que se alcanza a ver desde arriba son cosas distintas. La transparencia actual permite inspeccionar profundidades; no es una propiedad necesaria del modelo. Volver opaca la superficie no debería mover una boya, cambiar una profundidad ni alterar una colisión.

### Referencia uniforme para comparar

En la referencia uniforme (`base_velocity`), la dirección sigue el trazado y la rapidez es **75 unidades de suelo/s**, igual de margen a margen. La conservamos como control sin reparos (**V**), no como descripción del agua en toda la bajada.

### Caudal, pendiente y lecho: qué considerar después

- **Caudal:** es un volumen por tiempo, no la velocidad de una boya. En régimen estacionario, sin aportes laterales, el mismo caudal atraviesa dos secciones sucesivas. Si disminuye el **área mojada**, debe aumentar la velocidad media en esa sección (`Q = área × velocidad media normal`). No basta mirar el ancho en planta; tampoco esa media indica por sí sola cuál es el vector en la superficie. Primer ensayo posible: estrechar una sección manteniendo el caudal y comparar tiempos.
- **Pendiente longitudinal:** es la caída de cota río abajo, no el giro que vemos en pantalla ni el declive lateral de las terrazas. Influye en el movimiento junto con la geometría y la resistencia del lecho. Aún no modelamos cotas longitudinales ni fijamos una aceleración por grado de pendiente.
- **Lecho:** tenemos profundidad local y terrazas; no tenemos una rugosidad calibrada. La forma de la sección y su rugosidad son entradas distintas. Podemos comparar dos tramos con el mismo trazado y distinto fondo antes de decidir cómo se reparte la corriente. Las unidades del prototipo no están calibradas a metros ni a m³/s.

### Prueba 01 · Tres boyas a lo largo del río

Con **F5 → B**, el kayak queda en pausa. Se sueltan a la vez tres boyas al inicio del río: izquierda (amarilla), central (blanca) y derecha (rosa). En «Río navegable» también están las rocas y la bahía. A ×1, la amarilla queda casi quieta junto a la orilla y las otras dos pueden quedar en la estela de una piedra de la S. No se garantiza una llegada. La línea transversal marca el final del tramo; cada boya que llega conserva su tiempo. **V** repite la suelta en agua uniforme y sin obstáculos, donde sí pasan las tres.

**T** alterna entre la vuelta completa y la suelta corta original (recta → primera curva izquierda). Ambas consultan el mismo campo. **V** compara con la referencia uniforme, **R** repite la suelta actual y **B** vuelve al kayak.

1. En la recta, mirar si se adelanta alguna y si cambian de línea.
2. En la curva, observar por dónde pasan y en qué orden llegan. **Llegar primero no implica moverse más rápido**: en la referencia uniforme la boya interior recorre un arco más corto.
3. En el modelo angular, elegir dos trazos blancos, uno en el canal y otro cerca de la costa. Mirar cómo se desplazan respecto de la orilla, no respecto de la cámara. ¿Se puede anticipar por dónde pasará la boya antes de que llegue a la curva?

**Piel del agua:** el agua es plana y de pocos tonos, uno por profundidad. Encima viajan marcas claras de un solo tono con la velocidad real del campo, la misma que mueve al bote: finas y frecuentes en agua rápida, pocas y casi quietas en agua lenta, y río arriba en un eddy. En el borde de un reparo (estela, eddy o bahía) las marcas se juntan, se ven un poco más y corren a lo largo de la línea; cada objeto dice dónde está su borde con `eddyline`, y `line_amount` regula cuántas se juntan. El volumen y el blanco quedan reservados para la espuma y lo que sobresale. `river_surface.gd` arma la malla y `river_surface.gdshader` la pinta. Los tonos están en `TINT` (`river_bed.gd`); la intensidad de las marcas, en el último número de `mark`; su cantidad, en `amount`, y su tamaño, en `TILE`. `tests/river_surface.gd` compara lo dibujado con la corriente.

**Espuma y lenguas (primera prueba, 24 dic 2026):** el campo informa cuánta fuerza trae la corriente antes de los obstáculos (`rush`). En una *eddyline*, una almohada o un slide se juntan burbujas blancas chicas, más cuanto más fuerte es. En el resto, también en corriente suave, la espuma va suelta y en grupos, en el lugar de las marcas; en agua casi quieta casi no hay. `foam_shift` regula el relevo: 0, sólo marcas; 1, sólo espuma; hoy 0,5. La suelta es más escasa que la de rocas y *eddylines*, para que éstas se lean primero. Cada roca lleva además una franja fina de espuma en las caras que reciben la corriente (`add_collar`, `river_surface.gd`), según el ángulo y la fuerza: es sólo dibujo y no cambia cuánto empuja la almohada. En agua casi quieta o al reparo de otra roca, no aparece. Donde es fuerte y no hay nada, las marcas casi desaparecen y queda la lengua oscura. Se ajustan en `river_surface.gdshader` con `foam_amount` (0 la apaga) y `tongue_calm`. Es sólo dibujo.

**Transparencia del agua:** las terrazas y sus paredes se ven a través del agua, siempre por debajo de las marcas en importancia. Cuánto se notan es un dato de cada río: `water_clarity` en `RiverView` (inspector de Godot), de 0 (turbia, casi un solo tono) a 1, el agua más clara del juego. Empieza en 1, que se ve como el antiguo 0,4 (`CLEAREST` en `river_bed.gd`). Cambia sólo el dibujo del fondo y de la parte hundida de las rocas; la profundidad que usa la física es la misma.

**Rocas apoyadas:** cada roca es un solo cuerpo, de la cima al lecho (`river_rock_solid.gd`), y el agua lo corta. El contorno a flor de agua, que usan la corriente y los choques, es su sección a altura 0. Las caras cruzan la superficie con la misma pendiente y el mismo tono; altura, inclinación y aristas varían en cada roca, siempre igual en cada partida. `river_rock_sunken.gd` dibuja lo hundido hasta el fondo que encuentra: `VISIBLE` y `FADE` regulan cuánto se ve. `section(esquina, altura)` da el contorno a otra altura; lo usará el nivel del agua cuando **Q** tape o descubra rocas.

**Lectura de superficie (sólo en el ensayo de boyas):** los trazos blancos son una primera representación de la futura espuma. Cada trazo corto deriva con el agua local y se desvanece. No hay flechas ni una línea continua que revele la ruta. En el laboratorio usan el mismo paso de deriva que las boyas. Reemplazar el dibujo por espuma no debería cambiar ninguna trayectoria.

**Regla de juego en prueba:** la vena tiende a seguir la máxima profundidad, pero no copia cada curva del fondo. Al encontrar la margen cambia de dirección en ángulo. En este recodo el punto de desvío está colocado al 62 % del arco para poder discutir dónde debería ocurrir; no es una ley de reflexión especular ni un valor general para futuros mapas.

**Rapidez:** como primera aproximación, en los bajos la corriente superficial corre menos que en la franja profunda. No es una regla hidráulica universal: un estrechamiento somero puede acelerar el agua. Con **Q** se repite la suelta a caudal relativo ×1,35, ×0,75 o ×1, manteniendo fijas la sección mojada y la dirección. Esto permite aislar la rapidez sin afirmar que se hayan calculado un caudal en m³/s, una nueva altura de agua o la pendiente longitudinal.

**Qué evaluar primero:** con caudal ×1, ¿la vena sigue de largo lo suficiente y sale del desvío con el ángulo esperado? Sólo después comparar con **Q**. El caudal relativo es compartido: cambia también en navegación y se conserva al volver de las boyas. El control uniforme no lo usa.

### Pautas del modelo: qué probar y qué queda abierto

- **Qué puede desviar la vena:** además de una margen, un cambio muy abrupto del lecho o una roca lo bastante grande en el camino de la vena pueden cambiar el rumbo del tramo siguiente. No toda isóbata es una pared ni toda roca desvía la corriente principal: una piedra puede generar un reparo local sin mover el eje del río.
- **Eje y ancho son cosas distintas:** los segmentos del modelo definen el eje, no los bordes de la corriente. Para imaginar la franja que ocupa la vena en una sección transversal, tomar como referencia aproximadamente un tercio del ancho de agua y contrastarlo con el ancho local de la franja de máxima profundidad. Son dos referencias visuales, no una proporción fija ni un reparto del caudal en tres. El ancho puede variar a lo largo del mapa; queda abierta su relación con el caudal y la pendiente longitudinal, sin fijar todavía una fórmula.
- **Recodos someros:** como pauta al diseñar mapas, aproximadamente nueve de cada diez recodos bajos deberían tener agua reparada. Puede ser deriva muy lenta río abajo o un eddy suave que remonte. El resto puede estar expuesto a la vena. Es una pauta de distribución, no un sorteo por boya ni una cuota que se fuerce en este tramo corto.
- **Contacto con una margen:** el vector pierde la parte que empujaría hacia tierra; esa rapidez no se convierte en deslizamiento paralelo. En el modelo angular usamos el ancho de la terraza somera hasta el primer escalón como indicio de reparo. Si es ancha, el agua pierde también la deriva paralela y puede quedar prácticamente quieta junto a tierra. Si la franja profunda pasa pegada a la costa, la margen puede seguir llevando agua rápida. Es una regla de prueba del campo, no una colisión que inmovilice a la boya.

### Prueba 02 · Desvío y retención (modo angular)

**F5 → T**, sin remar, coloca el kayak en la recta previa al bloque central. **B → T → 2** repite la suelta con la boya blanca desde el mismo punto. Comparar el desplazamiento lateral *antes* del contacto, no un rebote al tocar la piedra. El bloque está marcado en el mapa con el lado de paso de la vena: su posición y radio ubican la aproximación, el desvío y la estela aguas abajo. Detrás de una roca hay reparo en estela (agua más quieta o que remonta), no un remolino circular. Las rocas no marcadas crean reparos locales sin redirigir todo el río. No es una simulación automática del impacto.

Con las boyas, **C** alterna **río navegable → roca grande → referencia → bajo interior de curva → río navegable**. No cambia el mapa del kayak. En «Roca grande», el bloque desvía la vena y deja estela con retorno local; no es un remolino que retenga boyas en órbita. Para aislar los bajos, elegí «Bajo interior de curva» y seguí a la amarilla con **1**.

- **Referencia:** sin cambio del lecho ni roca experimental. Leer el rumbo en los trazos de superficie y contrastarlo con la deriva de cada boya.
- **Bajo interior de curva:** en el primer recodo izquierdo, la elipse recorre casi todo el arco de la margen interior. Su eje sigue la costa y deja una franja de agua entre el retorno y tierra, incluso donde es más ancha. Con **1**, seguir la amarilla: baja por el lado del canal, gira y remonta paralela a la orilla. La vuelta es larga porque el reparo es largo, no porque el agua gire más rápido. Con **2** o **3**, comparar con las que pasan de largo. En el gran recodo derecho la terraza interior frena la deriva, pero no la invierte.
- **Roca grande:** aísla el mismo bloque de la recta navegable, sin la bahía, los bajos abrigados ni las demás rocas.

**Lectura de la maniobra:** una boya puede remontar y recircular sin llegar a la meta. No se retiene por azar ni por identidad: todas consultan el mismo campo. El indicador «en eddy» mide permanencia continua en el núcleo, no detiene la boya; las demás conservan sus propios tiempos de llegada. **1 / 2 / 3** cambia la cámara entre las tres sin repetir la suelta, **R** repite y **B** recupera el kayak.

**En el kayak:** entrar hacia la terraza clara por el interior del primer gran giro a izquierda después de la bahía y soltar **↑**. El casco puede remontar sin tocar la costa; al apuntar al canal y remar se puede salir. En el giro grande a derecha, probar la misma entrada lejos de una roca: en la parte abrigada la corriente sigue bajando, aproximadamente al 4,5 % de la rapidez base. La transición llega hasta el borde de la terraza, no hasta el centro del río. Las curvas de salida no reciben este efecto por tener poca profundidad. El kayak, las boyas del escenario inicial y sus trazos consultan los mismos dos reparos; las estelas y los contactos con las rocas del mapa navegable siguen actuando sobre el kayak.

**Deriva sin gobierno:** el campo expone un paso de deriva pasiva (`drift`) que recibe posición y tiempo, no el tipo de objeto ni una meta. Lo usan las boyas. Un remo suelto o un bote volcado podrán usar esa misma agua; su orientación, inercia o contactos propios se sumarían aparte. La recirculación es estable en este ensayo: no se fuerza una salida después de cierto tiempo.

**Giro:** **← / →** no fijan el rumbo al instante. El casco toma velocidad de giro, al soltar sigue un poco y se pasa, y enderezar cuesta porque hay que frenar ese giro. La corriente pondera el esfuerzo: **llevar la proa hacia río arriba cuesta y dejarla caer río abajo, ayuda**. Si el agua pega en la proa por la izquierda, girar a la izquierda tarda entre dos y tres veces más que girar a la derecha. El lado difícil se invierte cuando la proa pasa justo por río arriba o por río abajo, porque la corriente empieza a pegar en el otro costado. En agua casi quieta no hay diferencia, y en un eddy cuenta la dirección del retorno. Se ajusta con `TURN_AGAINST` y `TURN_WITH` en `river_hull.gd`. Más adelante se suma la turbulencia.

**Remada:** al mantener **↑**, el primer segundo acelera despacio, porque el casco tiene que vencer la inercia. Después la potencia sube hasta un pico. Si la remada sigue, a los 4 o 5 segundos la velocidad baja hacia un crucero más bajo. Al soltar, el impulso se disipa y la siguiente arrancada vuelve a empezar despacio.

**Corriente en el casco:** la proa y la popa sienten cada una su propia agua, también al remar. Al cruzar una *eddyline*, una punta va con la corriente y la otra con el retorno, y el casco gira. Cuánto gira depende del ángulo con que se ataca la línea, medido desde río arriba: a 20° no se nota, a 45° la proa cae unos 22° y a 90° unos 70°. Lo que el agua ya torció no aumenta ese ángulo, así que una salida suave no termina en una brusca. Corrigiendo a tiempo con el barrido se puede sostener la proa, incluso a 90°. Donde la vena cambia de rumbo sin que haya reparo, el casco no se tuerce. Al entrar, la misma regla lleva la proa río arriba; la desestabilización que eso produce queda para la etapa de inclinación. Actúa mientras se gobierna el bote; sin gobierno mandan la alineación y el pliegue. La posición sigue derivando con el agua del centro, igual que una boya. Se ajusta con `SHEAR_GRIP` (fuerza) y `SHEAR_ANGLE` (cuánto premia salir con poco ángulo) en `river_hull.gd`.

**Sin cambios de golpe:** la vena está hecha de tramos rectos, pero gira de a poco 40 unidades antes y después de cada unión (`TURN_BLEND` en `river_current.gd`). Cerca de la costa, el casco pierde sólo el avance hacia ella en las últimas 14 unidades y llega a tocarla despacio (`SHORE_BRAKE` y `SHORE_TOUCH` en `river_hull.gd`). El freno de una *eddyline* crece y se apaga de a poco, cuesta lo mismo en total y se deshace en la punta de la estela (`river_rock.gd`).

**Remada contra la corriente:** la remada llega a 84 en el pico y a 59 en el crucero, contra 75 de la vena y 54 junto a la orilla de la recta larga. Por eso en agua suave se remonta despacio, en la vena se pierde terreno, y el ferry cruza bajando poco. La velocidad del río no cambió.

**Casco sin remar:** si no se mantiene **↑** ni **← / →**, el rumbo queda un instante como se lo dejó, para poder clavar la línea de costado. Después la corriente lo gira despacio hacia el alineamiento más cercano con el flujo local, proa o popa a favor. De costado gira más rápido que casi alineado. Mientras se rema o se pide un giro, el rumbo sigue el control.

**Pliegue:** el casco consulta el agua en la proa y en la popa. El agua informa cuánto retiene un punto: eddy, bahía o estela. La roca y la costa retienen una punta cuando esa punta las toca. Si una punta queda más sujeta que la otra, la corriente arrastra el extremo libre y el casco gira alrededor de la punta retenida. Si ambas puntas quedan libres, sigue la alineación con el flujo local. La misma regla sirve para eddy, estela, roca y costa.

**Modelo visible:** el kayak es un modelo 3D animado que `craft_model.gd` muestra con la proyección isométrica del río. Las puntas del modelo coinciden con las que usa el casco para el pliegue, y lo que queda bajo la superficie no se dibuja. `river_hull.gd` decide en qué instancia está el personaje; el modelo solo la muestra. Las instancias y la pauta para sumar animaciones están en [06 — Personaje y kayak](06-character.md).

**Módulos:** el agua sigue en `river_current.gd`, incluida la retención de un punto. La pose y las reglas del casco viven en `river_hull.gd`: gobierno, alineación sin gobierno, pliegue sobre una punta retenida, remada con arranque lento y pico de potencia, deriva, estelas, orilla y contacto con rocas. `river_view.gd` arma el tramo, lee el control y dibuja. El mapa de este laboratorio sigue descrito en la vista; otro río debería poder alimentar las mismas reglas. Un remo suelto u otro casco alargado podrían usar la misma retención y el mismo pliegue.

Para verlo: **F5**, girar la proa de costado con **← / →**, soltar y no remar. El casco debería quedarse un instante de costado y después acomodarse despacio a favor de la corriente. Con **↑**, el rumbo se mantiene mientras se rema. Al soltar, también queda un instante antes de que la corriente lo gire. En el primer recodo, entrar de costado hasta que una punta quede en el retorno y la otra en la corriente: sin remar, el casco debería plegarse sobre el flujo. Lo mismo al apoyar una punta en una roca o en la costa. Si llega a la franja que remonta, sigue retrocediendo.

## Corriente contra obstáculos (definido el 24 dic 2026)

**Construido:** almohada, slide y desvío suave, planos, en todas las rocas. Adrian lo probó el 24 dic y pidió una almohada más retentiva y un slide más leve. Se ajustan en `river_rock.gd` con `PILLOW_BOUNCE` (rebote), `PILLOW_HOLD` (retención), `SLIDE_BOOST` (aceleración) y `strike_reach` (desde qué distancia se siente). Todas las rocas tienen silueta propia (`SHAPES`: ancha, diagonal, cuña, redonda y larga) y se chocan por sus caras. Lomo, hueco y volumen: sin construir. La fuerza no cambia todavía el tipo de fenómeno al mover el caudal con **Q**.

**Estela:** nace en los hombros, lo más ancho de la roca, y `EDDY_FENCE` (`river_current.gd`) regula cuánto cuesta entrar.

Acordado con Adrian. El ángulo se mide entre la corriente y la perpendicular a la cara: 0° es de frente, 90° es paralelo.

| Fenómeno | Cuándo | Qué hace el agua | Qué siente el bote |
|---|---|---|---|
| **Almohada** | Roca que sobresale, cara ancha, corriente fuerte, casi de frente | Rebota y se amontona contra la cara | Un colchón: frena antes de tocar y empuja hacia el lado más cercano |
| **Slide** | Igual, pero la corriente choca a más de 45° | Resbala por la cara y se acelera | Lo acompaña por el costado, un poco más rápido y casi sin tocar |
| **Desvío suave** | Roca que sobresale, corriente suave | Se abre hacia los costados | Un slide muy débil, sin rebote |
| **Lomo** | Roca apenas tapada o que sobresale poco, corriente fuerte | Pasa por encima, sin almohada ni slide | Con impulso y proa derecha pasa; lento o de costado roza y puede trabarse un momento |
| **Hueco** | Detrás de un lomo | Cae y vuelve hacia la roca | Los chicos frenan; los grandes retienen y hay que remar o salir por un costado |

- **De almohada a slide** se pasa de a poco alrededor de los 45°: en el medio hay una mezcla.
- **Tapada o no** depende de la altura de cada roca y del caudal (**Q**). La misma roca puede ser almohada con poca agua y lomo con mucha.
- **Volumen y vuelco** quedan para después. La almohada terminará siendo un relieve que puede volcar.
- **Formas:** hay dos rocas de prueba en la recta larga (tecla **G**) y el resto del río reparte cinco siluetas, facetadas o redondeadas. `scatter_rocks` (`river_view.gd`) suma rocas después de la bahía con semilla fija y deja libres la franja profunda y el interior de los dos giros grandes. Las piedras de orilla no se chocan ni cambian el agua.
