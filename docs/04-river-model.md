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

### Agua y superficie

**Piel del agua:** el agua es plana y de un solo tono (`WATER`, en `river_bed.gd`). Encima viajan marcas claras de un solo tono con la velocidad real del campo, la misma que mueve al bote: finas y frecuentes en agua rápida, pocas y casi quietas en agua lenta, y río arriba en un eddy. En el borde de un reparo (estela, eddy o bahía) las marcas se juntan, se ven un poco más y corren a lo largo de la línea; cada objeto dice dónde está su borde con `eddyline`, y `line_amount` regula cuántas se juntan. El volumen y el blanco quedan reservados para la espuma y lo que sobresale. `river_surface.gd` arma la malla y `river_surface.gdshader` la pinta. La intensidad de las marcas, en el último número de `mark`; su cantidad, en `amount`, y su tamaño, en `TILE`. `tests/river_surface.gd` compara lo dibujado con la corriente.

**Espuma y lenguas (primera prueba, 24 dic 2026):** el campo informa cuánta fuerza trae la corriente antes de los obstáculos (`rush`). En una *eddyline* o una almohada se juntan burbujas blancas chicas, más cuanto más fuerte es. En el resto, también en corriente suave, la espuma va suelta y en grupos, en el lugar de las marcas; en agua casi quieta casi no hay. `foam_shift` regula el relevo: 0, sólo marcas; 1, sólo espuma; hoy 0,5. La suelta es más escasa que la de rocas y *eddylines*, para que éstas se lean primero. Cada roca lleva además una franja fina de espuma en las caras que reciben la corriente (`add_collar`, `river_surface.gd`), según el ángulo y la fuerza: es sólo dibujo y no cambia cuánto empuja la almohada. En agua casi quieta o al reparo de otra roca, no aparece. Donde es fuerte y no hay nada, las marcas casi desaparecen y queda la lengua oscura. Se ajustan en `river_surface.gdshader` con `foam_amount` (0 la apaga) y `tongue_calm`. Es sólo dibujo.

**Fondo:** las terrazas de profundidad no se dibujan desde el 27 dic 2026, pero el dato queda (`DEPTH` y `deep_band`, en `river_bed.gd`): lo usan la corriente y la parte hundida de las rocas. Esa parte sí se ve a través del agua: `water_clarity`, en `RiverView`, dice cuánto, de 0 (opaca) a 1. Las rocas del todo sumergidas volvieron el 28 dic 2026 (ver «Huecos»); falta poblar los bajos con piedras del fondo.

**Fondo visible:** en la primera terraza, la somera, se ven a través del agua arena y pocas piedras hundidas, con volumen y facetadas como el resto (`river_shoal.gd`). Una grande cada tanto, casi siempre con chicas al lado; más apagadas cuanto más lejos de la orilla, así que no hay una línea entre terrazas. La franja es ancha del lado de adentro de las curvas y casi no existe donde el canal pasa pegado: sirve para leer por dónde está hondo. Es sólo dibujo: no se chocan ni mueven el agua. Responde a `water_clarity`.

**Rocas apoyadas:** cada roca es un solo cuerpo, de la cima al lecho (`river_rock_solid.gd`), y el agua lo corta. El contorno a flor de agua, que usan la corriente y los choques, es su sección a altura 0. Las caras cruzan la superficie con la misma pendiente y el mismo tono; altura, inclinación y aristas varían en cada roca, siempre igual en cada partida. `river_rock_sunken.gd` dibuja lo hundido hasta el fondo que encuentra: `VISIBLE` y `FADE` regulan cuánto se ve. `section(esquina, altura)` da el contorno a otra altura; lo usará el nivel del agua cuando **Q** tape o descubra rocas.

**La vena (reglas acordadas con Adrian, 29 dic 2026):** a partir de dos infografías suyas (`docs/reference/photo_5017190446991609355_x.jpg` y `…356_x.jpg`). Reemplazan los puntos de desvío puestos a mano. Valen para cualquier cauce (`river_thread.gd`):

- **Sigue derecho hasta que la orilla la dobla.** Entra a la curva con el rumbo que traía, choca con la margen de afuera y va pegada a ella. Dónde choca sale de la forma: a mitad de una curva cerrada, más abajo en una abierta.
- **Al salir sigue más o menos recta** y vuelve de a poco al medio (`SETTLE`). No busca la costa interna de la curva siguiente.
- **El pozo se cava donde ella se recuesta** (`deep_band`, `river_bed.gd`): contra la margen de afuera, algo más ancho que lo hondo de una recta, con la playa del lado de adentro.
- **En el pozo toda el agua afloja un 15 %** (`POOL`, `river_current.gd`), porque hay más hondura para la misma agua. A lo ancho, lo más rápido sigue siendo afuera. En un paso angosto no se aplica.
- **Los rápidos no dependen de la curva.** Que vayan en las rectas y los pozos en las curvas vale para ríos de llanura; en uno de montaña hay rápidos en los dos lados (Adrian). Los pone el mapa.

**El cauce es un dato:** `river_map.gd` tiene lo que pide este río: tramos (largo, grados, corrimiento), márgenes, escalones, olas y rocas. `river_course.gd` lo convierte en lugares del mundo. Otro río es otro archivo como ése.

**Rapidez:** como primera aproximación, en los bajos la corriente superficial corre menos que en la franja profunda. No es una regla hidráulica universal: un estrechamiento somero puede acelerar el agua. Con **Q** se repite la suelta a caudal relativo ×1,35, ×0,75 o ×1, manteniendo fijas la sección mojada y la dirección. Esto permite aislar la rapidez sin afirmar que se hayan calculado un caudal en m³/s, una nueva altura de agua o la pendiente longitudinal.

**Qué evaluar primero:** con caudal ×1, ¿la vena sigue de largo lo suficiente y sale del desvío con el ángulo esperado? Sólo después comparar con **Q**.

### Pautas del modelo: qué probar y qué queda abierto

- **Qué puede desviar la vena:** además de una margen, un cambio muy abrupto del lecho o una roca lo bastante grande en el camino de la vena pueden cambiar el rumbo del tramo siguiente. No toda isóbata es una pared ni toda roca desvía la corriente principal: una piedra puede generar un reparo local sin mover el eje del río.
- **Eje y ancho son cosas distintas:** los segmentos del modelo definen el eje, no los bordes de la corriente. Para imaginar la franja que ocupa la vena en una sección transversal, tomar como referencia aproximadamente un tercio del ancho de agua y contrastarlo con el ancho local de la franja de máxima profundidad. Son dos referencias visuales, no una proporción fija ni un reparto del caudal en tres. El ancho puede variar a lo largo del mapa; queda abierta su relación con el caudal y la pendiente longitudinal, sin fijar todavía una fórmula.
- **Recodos someros:** como pauta al diseñar mapas, aproximadamente nueve de cada diez recodos bajos deberían tener agua reparada. Puede ser deriva muy lenta río abajo o un eddy suave que remonte. El resto puede estar expuesto a la vena. Es una pauta de distribución, no un sorteo por boya ni una cuota que se fuerce en este tramo corto.
- **Contacto con una margen:** el vector pierde la parte que empujaría hacia tierra; esa rapidez no se convierte en deslizamiento paralelo. En el modelo angular usamos el ancho de la terraza somera hasta el primer escalón como indicio de reparo. Si es ancha, el agua pierde también la deriva paralela y puede quedar prácticamente quieta junto a tierra. Si la franja profunda pasa pegada a la costa, la margen puede seguir llevando agua rápida. Es una regla de prueba del campo, no una colisión que inmovilice a la boya.

### Prueba 02 · Desvío y retención (modo angular)

En la recta previa al bloque central, derivar sin remar y mirar el desplazamiento lateral *antes* del contacto, no un rebote al tocar la piedra. El bloque está marcado en el mapa con el lado de paso de la vena: su posición y radio ubican la aproximación, el desvío y la estela aguas abajo. Detrás de una roca hay reparo en estela (agua más quieta o que remonta), no un remolino circular. Las rocas no marcadas crean reparos locales sin redirigir todo el río. No es una simulación automática del impacto.

**Reparos de la costa (`river_shelters.gd`):** una sola regla: si la margen se aparta más rápido de lo que el agua puede seguirla, ahí no llega la corriente. Nadie los coloca.

- **Interior de una curva:** en una cerrada el agua remonta, con un eddy que recorre casi todo el arco; en una abierta sólo baja muy lento, al 4,5 %. El límite es un radio de unas 2,1 veces el ancho del río (`TIGHT`). Con más corriente, el eddy vuelve más rápido.
- **Bahía:** la margen se abre y se vuelve a cerrar. El borde va de punta a punta de la boca. Si se abre de golpe, remonta; si se abre de a poco, el agua queda quieta (`ABRUPT`).
- **En este río:** las dos primeras curvas giran 80° y remontan; las dos últimas giran 50° y no.

**En el kayak:** entrar hacia el agua calma por el interior de la primera curva y soltar **↑**. El casco puede remontar sin tocar la costa; al apuntar al canal y remar se puede salir. En la tercera, probar la misma entrada: la corriente sigue bajando, pero apenas. A la bahía se entra con la proa un poco río abajo.

**Deriva sin gobierno:** el campo expone un paso de deriva pasiva (`drift`) que recibe posición y tiempo, no el tipo de objeto ni una meta. Lo usan las pruebas automáticas (`tests/river_current.gd`). Un remo suelto o un bote volcado podrán usar esa misma agua; su orientación, inercia o contactos propios se sumarían aparte. La recirculación es estable en este ensayo: no se fuerza una salida después de cierto tiempo.

**Giro:** **← / →** no fijan el rumbo al instante. El casco toma velocidad de giro, al soltar sigue un poco y se pasa, y enderezar cuesta porque hay que frenar ese giro. La corriente pondera el esfuerzo: **llevar la proa hacia río arriba cuesta y dejarla caer río abajo, ayuda**. Si el agua pega en la proa por la izquierda, girar a la izquierda tarda entre dos y tres veces más que girar a la derecha. El lado difícil se invierte cuando la proa pasa justo por río arriba o por río abajo, porque la corriente empieza a pegar en el otro costado. En agua casi quieta no hay diferencia, y en un eddy cuenta la dirección del retorno. Se ajusta con `TURN_AGAINST` y `TURN_WITH` en `river_hull.gd`. Más adelante se suma la turbulencia.

**Remada:** al mantener **↑**, el primer segundo acelera despacio, porque el casco tiene que vencer la inercia. Después la potencia sube hasta un pico. Si la remada sigue, a los 4 o 5 segundos la velocidad baja hacia un crucero más bajo. Al soltar, el impulso se disipa y la siguiente arrancada vuelve a empezar despacio.

**Corriente en el casco:** la proa y la popa sienten cada una su propia agua, también al remar. Al cruzar una *eddyline*, una punta va con la corriente y la otra con el retorno, y el casco gira. Cuánto gira depende del ángulo con que se ataca la línea, medido desde río arriba: a 20° no se nota, a 45° la proa cae unos 22° y a 90° unos 70°. Lo que el agua ya torció no aumenta ese ángulo, así que una salida suave no termina en una brusca. Corrigiendo a tiempo con el barrido se puede sostener la proa, incluso a 90°. Donde la vena cambia de rumbo sin que haya reparo, el casco no se tuerce. Al entrar, la misma regla lleva la proa río arriba; la desestabilización que eso produce queda para la etapa de inclinación. Actúa mientras se gobierna el bote; sin gobierno mandan la alineación y el pliegue. La posición sigue derivando con el agua del centro, igual que una boya. Se ajusta con `SHEAR_GRIP` (fuerza) y `SHEAR_ANGLE` (cuánto premia salir con poco ángulo) en `river_hull.gd`.

**Sin cambios de golpe:** la vena está hecha de tramos rectos, pero gira de a poco 40 unidades antes y después de cada unión (`TURN_BLEND` en `river_current.gd`). Cerca de la costa, el casco pierde sólo el avance hacia ella en las últimas 14 unidades y llega a tocarla despacio (`SHORE_BRAKE` y `SHORE_TOUCH` en `river_hull.gd`). El freno de una *eddyline* crece y se apaga de a poco, cuesta lo mismo en total y se deshace en la punta de la estela (`river_rock.gd`).

**Remada contra la corriente:** la remada llega a 84 en el pico y a 59 en el crucero, contra 75 de la vena y 54 junto a la orilla de la recta larga. Por eso en agua suave se remonta despacio, en la vena se pierde terreno, y el ferry cruza bajando poco. La velocidad del río no cambió.

**Casco sin remar:** si no se mantiene **↑** ni **← / →**, el rumbo queda un instante como se lo dejó, para poder clavar la línea de costado. Después la corriente lo gira despacio hacia el alineamiento más cercano con el flujo local, proa o popa a favor. De costado gira más rápido que casi alineado. Mientras se rema o se pide un giro, el rumbo sigue el control.

**Pliegue:** el casco consulta el agua en la proa y en la popa. El agua informa cuánto retiene un punto: eddy, bahía o estela. La roca y la costa retienen una punta cuando esa punta las toca. Si una punta queda más sujeta que la otra, la corriente arrastra el extremo libre y el casco gira alrededor de la punta retenida. Si ambas puntas quedan libres, sigue la alineación con el flujo local. La misma regla sirve para eddy, estela, roca y costa.

**Modelo visible:** el kayak es un modelo 3D animado que `craft_model.gd` muestra con la proyección isométrica del río. Las puntas del modelo coinciden con las que usa el casco para el pliegue, y lo que queda bajo la superficie no se dibuja. `river_hull.gd` decide en qué instancia está el personaje; el modelo solo la muestra. Las instancias y la pauta para sumar animaciones están en [06 — Personaje y kayak](06-character.md).

**Módulos:** el agua sigue en `river_current.gd`, incluida la retención de un punto. La pose y las reglas del casco viven en `river_hull.gd`: gobierno, alineación sin gobierno, pliegue sobre una punta retenida, remada con arranque lento y pico de potencia, deriva, estelas, orilla y contacto con rocas. `river_view.gd` arma el tramo y dibuja. El casco no lee el teclado: obedece las órdenes de `craft_orders.gd` (remar, girar a cada lado), que en cada cuadro escribe quien lo maneja. Hoy es `craft_keyboard.gd`; una IA u otra persona sólo necesitan su propio `command`. Un movimiento nuevo, como el canteo, suma su orden ahí y así sirve para cualquiera que maneje. El mapa de este laboratorio sigue descrito en la vista; otro río debería poder alimentar las mismas reglas. Un remo suelto u otro casco alargado podrían usar la misma retención y el mismo pliegue.

Para verlo: **F5**, girar la proa de costado con **← / →**, soltar y no remar. El casco debería quedarse un instante de costado y después acomodarse despacio a favor de la corriente. Con **↑**, el rumbo se mantiene mientras se rema. Al soltar, también queda un instante antes de que la corriente lo gire. En el primer recodo, entrar de costado hasta que una punta quede en el retorno y la otra en la corriente: sin remar, el casco debería plegarse sobre el flujo. Lo mismo al apoyar una punta en una roca o en la costa. Si llega a la franja que remonta, sigue retrocediendo.

## Corriente contra obstáculos (definido el 24 dic 2026)

**Construido:** almohada, slide y desvío suave, planos, en todas las rocas. Adrian lo probó el 24 dic y pidió una almohada más retentiva y un slide más leve. Se ajustan en `river_rock.gd` con `PILLOW_BOUNCE` (rebote), `PILLOW_HOLD` (retención), `SLIDE_BOOST` (aceleración) y `strike_reach` (desde qué distancia se siente). Todas las rocas tienen silueta propia (`SHAPES`: ancha, diagonal, cuña, redonda y larga) y se chocan por sus caras. Volumen: una prueba, en pausa. **Q** todavía no cambia el nivel del agua ni el tipo de fenómeno.

**Retirado:** el lomo y el hueco de las rocas tapadas (27 dic 2026) y las rocas bajas de cara plana, con su eddy espumoso (28 dic 2026). Eran ensayos que no funcionaron. Lo que quedó en su lugar está en «Huecos». La tabla de abajo conserva la definición acordada.

**Estela:** nace en los hombros, lo más ancho de la roca, y `EDDY_FENCE` (`river_current.gd`) regula cuánto cuesta entrar.

Acordado con Adrian. El ángulo se mide entre la corriente y la perpendicular a la cara: 0° es de frente, 90° es paralelo.

| Fenómeno | Cuándo | Qué hace el agua | Qué siente el bote |
|---|---|---|---|
| **Almohada** | Roca que sobresale, cara ancha, corriente fuerte, casi de frente | Rebota y se amontona contra la cara | Un colchón: frena antes de tocar y empuja hacia el lado más cercano |
| **Slide** | Igual, pero la corriente choca a más de 45° | Resbala por la cara y se acelera | Lo acompaña por el costado, un poco más rápido y casi sin tocar |
| **Desvío suave** | Roca que sobresale, corriente suave | Se abre hacia los costados | Un slide muy débil, sin rebote |
| **Lomo** | Roca apenas tapada o que sobresale poco, corriente fuerte | Pasa por encima, sin almohada ni slide | Con impulso y proa derecha pasa; lento o de costado roza y puede trabarse un momento |
| **Eddy espumoso** | Roca que asoma muy poco o roza la superficie, o corriente media | La rodea y vuelve por detrás con mucha espuma | Como el reparo de otras rocas; más adelante, algo inestable |
| **Hueco** | Detrás de un lomo | Cae y vuelve hacia la roca | Los chicos frenan; los grandes retienen y hay que remar o salir por un costado |

- **De almohada a slide** se pasa de a poco alrededor de los 45°: en el medio hay una mezcla.
- **Tapada o no** depende de la altura de cada roca y del caudal (**Q**). La misma roca puede ser almohada con poca agua y lomo con mucha.
- **La almohada en el bote** (31 dic 2026): el casco la siente en la proa, el medio y la popa (`feel_cushion`, `river_hull.gd`). Empuja para atrás, casi tanto como la corriente (`CUSHION_PUSH`), y desequilibra ([`06-character.md`](06-character.md), «Equilibrio y energía»).
- **Formas:** hay dos rocas de prueba en la recta larga (tecla **G**) y el resto del río reparte cinco siluetas, facetadas o redondeadas. `scatter_rocks` (`river_view.gd`) suma rocas después de la bahía con semilla fija y deja libres la franja profunda y el interior de los dos giros grandes. Las piedras de orilla no se chocan ni cambian el agua.

## Desnivel

El río baja en escalones cortos. `river_slope.gd` dice a qué altura está el agua en cada punto (`level`) y dibuja la caída. Cada escalón es un dato de `LEDGES` (`river_view.gd`): dónde está, cuánto baja, cuánto se proyectan sus puntas y, en una recta, qué brazo es más largo. La forma sale de reglas que valen para cualquier mapa:

- Es una medialuna: el centro queda río arriba y los brazos bajan por las costas.
- En una curva, el brazo largo va por la margen de afuera, más cuanto más cerrada es.
- Si un brazo pisa al escalón que sigue, los dos se acortan.
- El borde es quebrado.
- **Bajadas:** entre dos rocas vecinas de la misma línea que sobresalen, el agua cae en una lengua lisa, apenas más oscura y sin espuma, que se afina río abajo. No tiene borde propio: se funde con lo que hay a cada lado y se dibuja con las mismas manchas de la corriente, en oscuro, que crecen y se deforman (`add_glide`, `river_surface.gd`; `glide_amount`, en el shader, dice cuánto oscurece). Sale de `open_mouths` (`river_slope.gd`): el paso tiene que medir entre 20 y 120 unidades (`TONGUE_GAP`), y cuanto más ancho, más larga la lengua. Entre una roca y un hueco no hay.

Conviene separarlos de forma despareja: dos cerca y otros lejos, para que no parezcan una escalera. El kayak mide 68 unidades y unos 2,7 m, así que 10 cm son 2,5 unidades. `warp` tuerce la malla del agua para seguir la forma del borde.

### Rocas sobre un escalón

El mapa dice dónde va cada roca (`LEDGE_ROCKS`, `river_view.gd`) y si queda al ras. Lo que pasa ahí sale de reglas, y valen para cualquier roca que toque el borde (`take`, `river_slope.gd`):

- **Sobresale:** parte el escalón. A los dos lados el agua se junta y corre más rápido (`jet` y `JET`, `river_rock.gd`), la caída es más abrupta y tiene más espuma (`bite`). Abajo queda el eddy de siempre.
- **Al ras:** es parte del borde. El agua le pasa por encima sin desviarse, con un lomo leve (`HUMP`), y cae detrás, siguiendo su contorno. No se choca ni deja eddy: deja un hueco. Se ve bajo el agua.
- **Dónde:** casi siempre cerca de la costa. Las que sobresalen no tapan la franja profunda; las que quedan al ras sí pueden ir ahí. Contra la costa, o están calzadas o dejan pasar al kayak: un hueco intermedio es una trampa (`tests/river_current.gd` lo controla).

### Rocas de costa

**Regla (Adrian):** toda roca de la costa, del tamaño que sea, se funde con ella: mitad en tierra y mitad en el agua. Lo hace `melt` (`river_view.gd`) con cualquier roca, venga del mapa, de un escalón o del sembrado:

- Es de la costa si entre ella y la orilla no entra el kayak. Entonces se arrima y se clava.
- Si es más alta que la barranca, sigue tierra adentro. Si es más baja, sale de la pared (`in_wall`).
- Donde la barranca le da la espalda a la cámara, la tierra tapa la parte de abajo (`bank_sight`).
- Las tapadas por el agua no entran en la regla.

Falta charlar cómo sembrar para que se vea realista o arme el rápido que se busca.

La grande, además de eso, angosta el cauce:

Una roca que nace en tierra y se mete en el río (`HEADLANDS`, `river_view.gd`). Es una roca como las demás: el contorno que se ve es el que choca, desvía el agua y deja un eddy atrás. Además:

- **Angosta el cauce:** `open_banks` da las márgenes que siente el agua. El canal profundo y la vena se corren al paso que queda, desde antes de la punta, y detrás se abren de a poco (`pinch`, `river_rock.gd`).
- **Acelera el agua:** el mismo caudal por menos ancho corre más rápido. En la mitad del ancho iría al doble; una parte la toma la hondura (`SQUEEZE`, `river_current.gd`), y queda cerca de 1,6 veces, pareja de lado a lado.
- **Apoya en tierra:** el cuerpo sigue tierra adentro y la barranca lo corta donde corresponde (`shore_cut`, `river_rock_solid.gd`).
- **Dónde:** las muy altas, en la margen lejana; en la cercana taparían el paso. Las comunes van en las dos.
- **Costa rocosa:** un tramo con las dos márgenes llenas de estas rocas, del tamaño de las grandes de siempre (radio 30 a 54), casi pegadas y con algún claro (`ROCKY_COAST` y `place_rocky_coast`, `river_view.gd`). Se chocan y hacen su eddy, pero no angostan el cauce: para eso tienen que tomar buena parte del ancho. Frente a una roca del medio se meten menos y dejan paso (`PASSAGE`). Detrás, en tierra, hay otras que son sólo dibujo.
- **Después:** dos enfrentadas son un cañadón; el campo ya acepta las dos márgenes, pero falta probarlo. Adrian prevé una cámara más frontal para eso; todavía no se trabaja con cambios de cámara.

### Montones

Una roca grande de la costa **de la que salen otras más chicas**. Es un solo obstáculo macizo y sirve para tener formas distintas (Adrian, 29 dic 2026).

- **Siempre en la costa.** El primer intento, con piedras encimadas en medio de la corriente, se leía como piedras sueltas con agua entre ellas: un colador.
- **La unión:** se recorta una roca contra la otra, como la tierra recorta a una roca de costa. De las chicas se dibuja sólo lo que asoma y queda una arista (`build_pile`, `river_rock_solid.gd`). Van apenas más claras, para que la unión se lea cuando dos caras caen en el mismo tono.
- **Para el agua**, cuenta el contorno de todas juntas. **Para el casco**, las caras de cada una: se choca con lo que se ve.
- **Formas** (`PILES`, `river_rock.gd`): `hombro`, `escolta` y `trepada`. Van en cualquiera de las dos márgenes y se pueden espejar. Dónde, lo dice el mapa (`PILES`, `river_map.gd`).
- **Pendiente, rocas separadas que actúan juntas:** es otra cosa. Pasa agua entre ellas; algunas arman almohada y otras terminan siendo sifones o coladores. Se define más adelante.

### Huecos

Detrás de toda roca tapada, sobre un escalón o en agua pareja, hay un hueco (`river_hole.gd`): el agua cae siguiendo el contorno de la roca, parte vuelve hacia ella y se llena de espuma.

- **Fuerza:** sale del ancho de la roca y de lo que cae el agua. Los chicos frenan; en los grandes el agua vuelve y retienen. `GRIP` regula cuánto; se subió el 31 dic 2026 porque a Adrian se le pasaban fácil. Para el equilibrio cuenta entero desde donde el bote queda trabado (`grab`).
- **Salida:** remando derecho se pasa. A la deriva, el agua escurre de a poco hacia los costados (`SPILL`) y termina soltando.
- **El casco:** cada punta siente su agua, así que entrar torcido lo gira.
- **Fuera de un escalón:** el agua sube apenas sobre la roca, cae detrás y recupera su altura. Cuanta más agua encima (`cover`), menos cae, menos retiene y menos se ve la roca: apenas una sombra (`veil`, `river_rock_sunken.gd`). Se colocan en `SUNKEN_ROCKS` (`river_view.gd`).
- **Espuma con volumen:** en todo hueco, un colchón que se levanta detrás de la caída y se deshace río abajo en la espuma plana (`river_foam.gd` y su shader). Son capas apiladas que recortan los bultos con el mismo ruido y la misma velocidad que las manchas del agua, en tres tonos planos. `TALL` dice cuánto sube, `lumps` cuánto se despegan los bultos y `TILE` su tamaño; más fuerte el hueco, más alto. Es más alto en el medio y bajo en los costados, por donde el agua escapa. Los bultos ruedan río arriba y chocan contra la caída (`ROLL`), más rápido de lo que el agua empuja al kayak: es la única parte del dibujo que no copia la corriente. Lo que pasa la altura de la cubierta (`DECK`) tapa el casco. No cambia cuánto retiene. El borde se deshace en burbujas chicas (`fray`) y saltan gotas donde pega la caída (`spray`).
- **El final de la espuma:** río abajo la espuma plana no termina en un borde fijo: el shader la corta en lenguas de distinto largo que cambian de a poco (`reach`, `river_surface.gdshader`; hasta dónde llega, `TAIL` en `add_boil`). Los trozos sueltos que corrían río abajo se probaron y se sacaron: a Adrian no le aportaban.
- **Pendiente, la caída del bote (Adrian, 28 dic 2026):** en los huecos grandes el bote tiene que hundirse un poco justo donde termina la bajada y, si no se maniobra, quedar de costado y volcar. Es física: se trabaja después de lo visual.

### Olas

Olas quietas de clase 2 y 3: el agua pasa por adentro y ellas no viajan, pero se arman, se inclinan, rompen y se deshacen (`river_wave.gd`). La forma se calcula igual en el dibujo (`river_wave.gdshaderinc`) y en el código (`form`), así que el kayak siente la ola que se ve. Si se cambia una, hay que cambiar la otra.

- **Dónde:** a la salida de cada roca grande de costa, donde el chorro se frena (`after`): el alto sale de la velocidad que pierde. Y donde las pida el mapa (`WAVES`, `river_view.gd`: lugar, alto y cuántas), siguiendo el camino de lo que flota.
- **Forma:** triangular, la primera más alta y cada una menor que la anterior; alrededor, olitas chicas.
- **Rompiente:** la espuma nace en la cresta y cae sobre la cara clara (`river_wave_foam.gdshader`). Salpica gotas (`river_wave_drops.gdshader`) y deja estelas blancas que se apagan hasta el color del agua.
- **El bote:** subirla frena y bajarla acelera (`WAVE_PULL`, `river_hull.gd`). La espuma le saca lo que lo lleva y algo de remada (`FOAM_GRIP`, `FOAM_PADDLE`); con `FOAM_GRIP` arriba de 1 empuja apenas río arriba. Falta afinar los valores jugando.

### Almohada y slide: el dibujo

Una roca hace una cosa o la otra, según cuánto de su ancho recibe el agua de frente (`blunt`, `river_rock.gd`). Los dos aparecen sólo en rocas grandes, con corriente fuerte y donde se puede remar.

- **Almohada:** cara ancha, de frente. Un colchón de la misma espuma que los huecos, más lento, apoyado contra la cara (`add_pillow`, `river_foam.gd`).
- **Slide:** roca de punta, diagonal o redonda (`river_slide.gd`). El agua se monta sin romper, así que no hay espuma: una lámina transparente que nace en el vértice, donde trepa casi medio metro (`HEIGHT`), y baja hacia los dos lados. Termina donde empieza la espuma del *eddyline*, roca abajo (`add_tail`). En una roca alta moja el pie; en una baja pasa por arriba.
- **Pendiente:** esto es dibujo. Lo que siente el bote sigue saliendo de `strike` (`river_rock.gd`), que todavía puede retener en una roca de punta. El slide va a servir de peralte y para boofear.

**Quién tapa a quién:** una roca va delante del kayak según de qué lado de su cara está el bote (`hides_boat`, `river_view.gd`), no según su centro.

Las rocas sueltas siguen la misma idea (`scatter_rocks`): la mayoría calzadas en la orilla, pocas adentro, y más grandes que chicas.

La altura no cambia la corriente: un escalón de orilla a orilla la deja pareja y la encauzan las rocas. `iso` proyecta un punto a la altura del agua en ese lugar; `flat` proyecta formas sueltas, como el cuerpo de una roca, que se apoya entero a la altura de su centro.
