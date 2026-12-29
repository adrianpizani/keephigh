# Keep High — Qué nos enseñan los manuales sobre el río

Propuesta para revisar juntos el [modelo actual](04-river-model.md). El aporte principal de los manuales no es agregar más zonas al mapa: es distinguir **por dónde va el agua**, **qué forma toma su superficie** y **qué le pasa a un casco que ocupa más de un punto de esa superficie**. La primera prueba puede hacerse en el laboratorio existente; las demás quedan como propuestas.

## 1. Qué conservar y qué revisar

- **Vena y recodos.** El manual de la EPA vincula la corriente con el caudal, el desnivel y el lecho; describe una vena que tiende a seguir hacia el exterior del recodo y bajos interiores donde pueden depositarse sedimentos. Esto respalda el patrón general del prototipo y que la vena no siga de inmediato cada giro. No valida el desvío al 62 % del arco, la franja de un tercio ni la proporción de recodos reparados. Nealy dibuja quiebres marcados sobre todo al hablar de crecidas: sirve como referencia visual, no como ley de rebote para cada curva. Antes de retocar esos valores, comparar **dónde** se abre hacia el exterior, **cuánto se abre** y **cómo vuelve a alinearse**, sin usar sólo el orden de llegada de las boyas. [EPA, PDF pp. 8–9][epa8] · [Nealy, PDF pp. 117–119][ne117]
- **Caudal, tirante y pendiente no son el mismo control.** El `Q` actual escala la rapidez con la geometría fija: conservarlo como ensayo de sensibilidad. Las crecidas de Nealy ilustran algo distinto: al subir la lámina de agua pueden cambiar las márgenes mojadas, desaparecer unos rápidos y aparecer otros. La EPA también distingue un *creek* con gran desnivel y muchos obstáculos de un río de gran volumen. Para el sandbox II–III, probar primero un cambio de geometría o de tirante (espesor local del agua) con la rapidez de entrada controlada; no hacer que un único multiplicador resuelva nivel, pendiente y dificultad. [EPA, PDF pp. 8–9][epa8] · [Nealy, PDF pp. 117–119][ne117] y [p. 122][ne122]
- **Conservar la deriva común.** El campo de `river_current.gd` es un buen punto de partida para contrastar trazos, boyas y casco. Hay dos simplificaciones que conviene hacer visibles: la rapidez base se deriva de terrazas con profundidades discretas, y el eddy elíptico tiene una órbita estable deliberada. Son controles útiles, no evidencia de que todo bajo frene en escalones ni de que todo reparo retenga indefinidamente.

## 2. Qué falta distinguir en el modelo

### A. Reparo y línea de reparo: el borde importa tanto como el centro

La EPA describe el reparo detrás de un obstáculo como un retorno que se alimenta donde vuelve a encontrarse la corriente. En el borde, el agua que baja pasa junto al agua que remonta: aparecen remolinos chicos y borbotones (*boils*). Describe también un efecto sobre el casco: la proa ya puede estar frenando o remontando mientras la popa todavía baja. El giro resultante no necesita un golpe contra la roca. Un reparo lento y un borde movido pueden coexistir. [EPA, PDF pp. 10–12][epa10]

**Hoy:** ya hay reparos largos, estelas y trazos; algunas estelas de roca tienen un freno lateral sólo al entrar (`entry_drag`). En el paso libre, `river_view.gd` toma una muestra del campo en la posición del casco; el rumbo lo cambia el control, no la diferencia de agua entre proa y popa. **Para probar:** medir la diferencia de velocidad a ambos lados del borde; usarla para ubicar la ruptura visual. En una segunda pasada, muestrear proa y popa y probar un giro pasivo suave donde las dos muestras discrepan. Mantener el avance del centro y no sumar ese giro como otro freno lateral. Sin giro añadido en agua uniforme; sin vuelco automático ni agitación aleatoria para esta prueba.

### B. Roca sumergida: una onda, una cresta que rompe y un hueco no son lo mismo

La EPA distingue una deformación de la superficie sobre un obstáculo sumergido, una cresta que rompe y un hueco con retorno suficientemente marcado como para retener flotantes. La distinción útil en juego es observable: **la forma puede quedar fija respecto al lecho mientras el agua pasa**; si hay recirculación sostenida, parte de la espuma vuelve hacia el pie del escalón. Una cresta blanca por sí sola no dice cuánto retiene. El tirante sobre el obstáculo es una variable de prueba, no un umbral universal; también importan la forma del obstáculo, la aproximación y el fondo de recepción. [EPA, PDF pp. 10–11][epa10] · [Nealy, PDF pp. 28–34 y 47–50][ne28]

**Hoy:** las rocas visibles ya ofrecen contactos, desvíos y reparos, pero un relieve bajo el agua no tiene un equivalente de ola fija jugable. **Para probar:** separar la altura visible de la superficie del movimiento de los trazos y de la colisión del casco. Una cresta anclada puede cabecear el kayak si decidimos representar ese efecto; no necesita empujarlo hacia atrás cada cierto tiempo. La boya puede atravesar la onda sin tocar el relieve. La prueba de retorno es otra variante.

### C. Hueco o rulo: importa por dónde vuelve el agua y por dónde sale

Nealy dibuja un retorno superficial hacia el salto, un flujo que continúa por debajo y una resaca lateral que puede guiar hacia un extremo. El ángulo del escalón, la forma del labio y la poza cambian la dirección y el alcance del retorno. Un rulo ancho y simétrico puede ofrecer menos salida lateral; dos reflujos también pueden converger antes de una salida. Sus dibujos de recirculación parcial y completa muestran por qué ver espuma volver no equivale a saber qué hace toda la columna de agua. [Nealy, PDF pp. 28–34][ne28] · [PDF pp. 47–50][ne47]

**Qué corregiríamos:** en el [plan original](02-prototype-plan.md) figura un «remolín» con fuerza rotacional o hacia abajo. Si la feature del segundo rápido es un **hueco**, no conviene reutilizar como definición la órbita en planta de `river_eddy.gd`, ni representarlo como una succión radial. Para un primer 2D alcanza una franja con retorno aguas arriba y una salida lateral explícita; la circulación vertical justifica esa abstracción, pero no hace falta simularla. Probar primero un hueco corto y con salida; reservar los más cerrados, la aireación como efecto físico y los contactos sumergidos para después.

### D. Lengua, pozón y rasgos de margen: no confundir apariencia con velocidad

- **Lengua y pozón.** Nealy dibuja una lengua de corriente que puede abrir una salida entre zonas de retorno; la EPA describe los pozones como lugares donde la corriente se disipa. Para nuestro tramo: modelar la entrada al pozón como una vena que sigue penetrando y pierde rapidez de manera gradual, con flancos más lentos. «Profundo» no debe volver lento a todo el pozón, ni rápido a todo el canal. La lengua se debería reconocer por la continuidad de los trazos hacia la salida, incluso con el lecho opaco. [EPA, PDF p. 11][epa11] · [Nealy, PDF p. 42][ne42]
- **Colchón delante de la roca, reparo detrás.** Nealy diferencia el abultamiento pegado a la cara de aguas arriba de una onda de presión algo más adelantada. El bloque central ya aparta la deriva antes del contacto; podemos aprovecharlo para que los trazos abiertos hacia los lados y, más adelante, un pequeño relieve indiquen ese desvío. Detrás del bloque, el retorno debería leerse distinto. No ponerles el mismo halo ni añadir una fuerza de rebote para producir la señal. [Nealy, PDF pp. 57–58][ne57]
- **Socavón y colador.** El manual distingue la cavidad erosionada bajo una margen y el obstáculo permeable al agua que detiene objetos. Sirven para detectar un límite del mapa actual: «si hay agua, el casco pasa» y «si la margen se ve sólida, el agua no pasa» no valen para todo tipo de geometría. Dejarlos fuera de H0; no aproximarlos con una roca circular ni con un hueco. [EPA, PDF p. 11][epa11]

## 3. Plan de pruebas para decidir juntos

> El ensayo de boyas (`B`, `T`, `V`) se quitó el 27 dic 2026. Los puntos 1, 2 y 4 lo mencionan: hoy habría que hacerlos con el kayak a la deriva.

1. **Primera sesión — ¿Se ve dónde cambia el sentido del agua?** Usar la suelta corta del bajo interior izquierdo (`B`, `T`, `1`; comparar con `2` y `3`), a ×1 y con el recodo derecho como control de deriva lenta sin retorno. Marcar tres muestras: canal, transición y reparo. Mirar qué trazos bajan, cuáles remontan y dónde se separan. Registrar rapidez y sentido local, no sólo cuánto tarda la boya en llegar. Repetir con el lecho opaco: el comportamiento debería ser el mismo y el borde debería seguir leyéndose sin flechas.
2. **Luego — ¿El casco gira por el contraste de corrientes?** En el mismo borde y lejos de roca y orilla, colocar el casco atravesado, sin entrada de control; comparar dos rumbos espejo y una repetición en agua uniforme (`V` como referencia de flujo para las boyas). Registrar las velocidades en proa y popa y el cambio de rumbo. Esperar que el signo del giro corresponda a qué extremo recibe la corriente que baja, y que ese giro desaparezca en el control. Si no podemos distinguir el borde en la prueba anterior, no ajustar el giro todavía.
3. **Próximo banco aislado — ¿Onda que deja pasar o hueco que devuelve?** En una recta con un único escalón oblicuo y una salida libre, comparar dos configuraciones de tirante sobre el escalón, con la misma condición de entrada. En la primera, espuma y flotante atraviesan la cresta sin que ésta se desplace; en la segunda, parte de la espuma vuelve hacia el labio y algunos flotantes se demoran o salen de costado. Son dos resultados buscados para ese escenario, no una regla para todo escalón. Soltar desde el centro y ambos extremos. Si sólo cambia el dibujo o el flotante rebota contra un collider, la prueba no demuestra retorno. Si funciona, agregar una tercera variante de labio, manteniendo el tirante, para ver si cambia el lado por el que salen.
4. **Después — ¿Se lee la salida del rápido antes de entrar al pozón?** Comparar la deriva central y la de los flancos desde la boca del pozón, con cámara y rapidez de entrada fijas. Buscar una transición gradual y una línea visible que continúe bajando. Repetir el control uniforme y la suelta corta del bloque para comprobar que la ola o la transición nueva no alteraron las referencias existentes.

Para arrancar juntos: **¿dónde esperamos ver la línea de reparo en el recodo izquierdo y qué pista alcanza para reconocerla desde el kayak?** Si los trazos ya la muestran, el siguiente trabajo es la respuesta del casco. Si no, el siguiente trabajo es la lectura del borde, antes de agregar turbulencia o una feature nueva.

## Fuentes y alcance

- Sabrina Sisul Hess, Escuela Patagónica de Aventura, *Manual introductorio al kayak de aguas blancas*, edición 2023: módulo 2, PDF pp. 8–11; p. 12 sólo por la descripción del casco al cruzar el borde.
- William J. Nealy, *Kayak. Manual animado de la técnica de aguas bravas*, 2.ª edición castellana, Desnivel, 2001: capítulo «Hidrotopografía» (el escaneo empieza el capítulo en PDF p. 26, impresa p. 29), más los esquemas de morfología en crecida (PDF pp. 117–119 y 122).
- Las páginas de los enlaces son del visor PDF. Se usaron las descripciones físicas y señales visuales, no técnicas de remado, equipo ni rescate. Los manuales aportan observaciones cualitativas; los escenarios y criterios de aceptación de arriba son propuestas para Keep High, no valores hidráulicos calibrados.

[epa8]: manuals/Manual%20Introductorio%20al%20Kayak%20de%20Aguas%20Blancas%202.pdf#page=8
[epa10]: manuals/Manual%20Introductorio%20al%20Kayak%20de%20Aguas%20Blancas%202.pdf#page=10
[epa11]: manuals/Manual%20Introductorio%20al%20Kayak%20de%20Aguas%20Blancas%202.pdf#page=11
[ne28]: manuals/KAYAK%20-%20Manual%20animado%20de%20la%20tecnica%20de%20aguas%20bravas.pdf#page=28
[ne42]: manuals/KAYAK%20-%20Manual%20animado%20de%20la%20tecnica%20de%20aguas%20bravas.pdf#page=42
[ne47]: manuals/KAYAK%20-%20Manual%20animado%20de%20la%20tecnica%20de%20aguas%20bravas.pdf#page=47
[ne57]: manuals/KAYAK%20-%20Manual%20animado%20de%20la%20tecnica%20de%20aguas%20bravas.pdf#page=57
[ne117]: manuals/KAYAK%20-%20Manual%20animado%20de%20la%20tecnica%20de%20aguas%20bravas.pdf#page=117
[ne122]: manuals/KAYAK%20-%20Manual%20animado%20de%20la%20tecnica%20de%20aguas%20bravas.pdf#page=122
