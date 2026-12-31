# Keep High — Prototype Plan

> Plan del primer prototipo jugable. Construcción conjunta — parte de lo acordado en [`01-first-impressions.md`](01-first-impressions.md).

---

## Objetivo del prototipo

Validar el **corazón del juego** antes de sumar logística, campaña o mapas grandes:

1. ¿El agua se siente viva y legible?
2. ¿El kayak responde bien al flujo, las rocas y las olas?
3. ¿El roll es tensión + habilidad, no frustración arbitraria?
4. ¿La vista isométrica permite leer la línea del río?

**No es objetivo del prototipo:** camioneta, logística, campaña, multijugador, ríos reales, rescates, nado activo, **NPC compañero**.

**Foco inicial:** el personaje moviéndose por el río y las físicas del mismo. Hay mucho por hacer antes de preocuparse por el compañero.

---

## Alcance: qué entra y qué no

### ✅ Dentro del sandbox (Fase 1)

| Sistema | Alcance mínimo |
|---------|----------------|
| **Río ficticio** | Tramo corto Clase II–III, diseñado a mano |
| **Agua** | Flujo direccional, zonas de velocidad distinta, olas chicas, un remolín, pozones |
| **Kayak** | Movimiento, inclinación, interacción con corriente y rocas |
| **Rocks / obstáculos** | Rocas que desvían, pueden volcar |
| **Roll** | 3 intentos por vuelco; combinación de teclas; margen de error por cansancio |
| **Nado** | 3 rolls fallidos → nado a la costa → sigue desde ahí. Sin energía, vuelve al último remanso (30 dic 2026; antes era fin del tramo) |
| **Cámara** | Isométrica fija o con seguimiento suave |
| **Objetivo** | Llegar al final del tramo (put out del sandbox) |

### ❌ Fuera del sandbox (fases posteriores)

- Logística (camioneta, camino, eventos)
- Porteo, rappel
- Rescate, nado activo, interacción con compañero
- **NPC compañero** *(premisa del juego final; fuera del sandbox inicial)*
- Campaña, desbloqueo de niveles
- Multijugador
- Ríos reales mapeados
- Carreras, trucos, puntuación por estilo
- Caudal variable

---

## Stack técnico

| Componente | Decisión | Notas |
|------------|----------|-------|
| **Motor** | Godot 4.x | Proyecto base verificado con 4.7.2 (Flatpak) |
| **Vista** | **2D isométrico** | Punto de partida; el kayak y el kayakista son un modelo 3D visto con esa proyección; otros objetos pueden seguir el mismo camino |
| **Lenguaje** | GDScript | Iteración rápida; C# solo si hace falta |
| **Física kayak** | `CharacterBody2D` o `RigidBody2D` + fuerzas custom | A evaluar en primera spike |
| **Agua** | Sistema custom (flow field + zonas) | No hay plugin listo para aguas blancas |
| **Arte v0** | Placeholders / primitivas / tiles simples | Estilo Zomboid suavizado → más adelante |
| **Control** | Teclado (PC) | Gamepad en iteración posterior |

### Setup del proyecto

- [x] Instalar Godot 4.x
- [x] Crear proyecto base Keep High y verificar el arranque de la escena principal (ver [README](../README.md))
- [ ] Confirmar en spike si 2D puro alcanza o hace falta 2.5D para algún elemento (rocas, agua)

---

## Enfoque técnico: el agua (propuesta)

El mayor riesgo del proyecto. Propuesta de arranque **simple pero extensible**:

### Modelo v0 — "flow field + zonas"

1. **Malla de flujo** sobre el río: cada celda tiene dirección y velocidad de corriente.
2. **Zonas especiales** (áreas trigger o tiles marcados):
   - Rápido (velocidad ↑)
   - Pozón (velocidad ↓, agua más calma)
   - Remolín (fuerza rotacional / hacia abajo)
   - Ola (impulso periódico o fuerza vertical)
3. **Kayak** recibe fuerzas del flow field + colisiones con rocas.
4. **Visual** desacoplado al inicio: color/animación según tipo de zona; shader de agua después.

### Por qué empezar así

- Iterar gameplay antes que simulación de fluidos real.
- Legible en isométrico: el jugador ve dónde corre fuerte el agua.
- Escalable: después se puede reemplazar por simulación más compleja sin cambiar el diseño del río.

### Criterio de éxito del agua

- [ ] El kayak acelera en rápidos y frena en pozones sin sentirse "magnetizado".
- [ ] Un remolín puede volcar si no se lee la línea.
- [ ] Se distingue visualmente dónde es seguro vs. peligroso.
- [ ] *Subjetivo:* alguien que kayakea en la vida dice "se entiende el río".

---

## El tramo ficticio ✅ (layout acordado)

Río inventado para el sandbox. Tramo corto: **2–4 minutos** de descenso.

### Layout (put-in → put-out)

```
[ PUT-IN ]
    ↓  agua calma — tutorial de remada
[ RÁPIDO I ]  olas pequeñas, corriente moderada
    ↓
[ POZÓN ]  pausa, línea de lectura, roca central visible
    ↓
[ RÁPIDO II ]  corriente más fuerte, canal estrecho
    ↓
[ REMOLÍN ]  feature clave — hay que rodearlo o atravesarlo con cuidado
    ↓
[ POZÓN FINAL ]
    ↓
[ PUT-OUT ]  meta del sandbox
```

### Features del tramo

| Feature | Grado aprox. | Propósito en prototipo |
|---------|--------------|------------------------|
| Agua calma | I | Aprender controles |
| Olas / riffles | II | Flujo básico |
| Rocas | II–III | Desvío, riesgo de vuelco |
| Remolín chico | III | Feature distintiva; test de roll |
| Pozones | — | Referencia visual de respiro |

### Pendiente — tramo

- [ ] Nombre del río ficticio *(ayuda a pensarlo como lugar real)*
- [ ] Duración objetivo fina (2 min vs. 5 min)

---

## Kayak — controles (propuesta v0)

| Input | Acción |
|-------|--------|
| ← / → | Girar la proa hacia la izquierda / derecha del bote, sin remar |
| ↑ (mantener) | Remar hacia la proa; el impulso se suma a la corriente y decae al soltar |
| ↓ | Sin acción: no se incluye remada hacia atrás en esta etapa |
| *(roll)* | Combinación de teclas — ver abajo |

### Física mínima

- Velocidad afectada por corriente del flow field.
- Colisión con roca → desvío + posible vuelco según ángulo y velocidad.
- Inclinación visual del kayak según dirección y estado (normal / volcado).

---

## Roll (borrador — por refinar juntos)

**Flujo:**
1. Vuelco → kayak pasa a estado `capsized`.
2. Ventana de tiempo: hasta **3 intentos** de roll.
3. Cada intento = **combinación de teclas** (propuesta: secuencia corta, ej. `→ + Space` o similar).
4. **Éxito** modulado por:
   - Timing dentro de la ventana
   - Nivel de cansancio (acumulado por remadas fuertes / tiempo)
   - Zona del río (remolín = más difícil)
5. **3 fallos** → nado hasta la costa. Cómo quedó: [06-character.md](06-character.md#equilibrio-y-energía).

### Propuesta de simplicidad v0

- Cansancio: barra simple que sube con el tiempo y baja en pozones.
- Remolín: reduce el margen de timing del roll (no instant fail).
- Input exacto de teclas: **pendiente** — lo probamos en el prototipo.

### Preguntas abiertas — roll

- [ ] ¿Roll en cualquier orientación o simplificamos a "volcado = QTE genérico" al inicio?
- [ ] ¿Feedback visual claro (barra de timing, indicador de intentos restantes)?

---

## Compañero NPC — fuera del sandbox inicial

Premisa del juego final: nunca kayakear solo. **En el sandbox no entra** — hay mucho por resolver antes (agua, kayak, roll).

Cuando toque sumarlo, las opciones serán:

| Opción | Esfuerzo | Descripción |
|--------|----------|-------------|
| **A. Solo visual** | Bajo | Kayak + sprite siguiendo al jugador |
| **B. IA básica** | Medio | Sigue la línea general del río |
| **C. IA completa** | Alto | Lee el río, elige línea, puede volcar |

Decisión diferida hasta que el core de río + kayak funcione.

---

## Hitos de desarrollo

| Hito | Entregable | Prioridad |
|------|------------|-----------|
| **H0 — Spike agua** | Kayak en rectángulo con flow field; se siente la corriente | 🔴 Primero |
| **H1 — Tramo jugable** | Layout completo con rocas, pozones, un remolín | 🔴 |
| **H2 — Vuelco + roll** | Vuelco por roca/remolín; 3 intentos; game over | 🔴 |
| **H3 — Polish mínimo** | Feedback visual, UI de intentos/cansancio, put-out claro | 🟡 |
| **H4 — Playtest externo** | Alguien que kayakea prueba y da feedback | 🟢 |
| *H5 — NPC* | *Compañero en el río* | *Post-sandbox* |

### H0 en pruebas cortas

1. **Encuadre (ángulo aprobado):** mantener la proyección isométrica y las orillas como referencia fija.
2. **Deriva (velocidad base aprobada):** 75 unidades de suelo/s en corriente uniforme. Ajustar según el cauce más adelante.
3. **Cámara (seguimiento aprobado):** seguir al bote sin girar ni cambiar el zoom, con espacio visible por delante río abajo.
4. **Controles (remada lista para probar):** orientar la proa hacia una orilla con ← / →. Comparar derivar sin remar con mantener ↑: el bote debería cruzar mientras sigue bajando. Soltar ↑ y observar el regreso progresivo a la deriva.
5. **Bahías:** se conserva la bahía chica del fondo (arriba a la derecha en pantalla, margen izquierda mirando río abajo). Se retiró la bahía grande de la orilla cercana.
6. **Primer eddy (listo para probar):** entrar remando en la bahía chica, soltar la remada junto a la espuma y comparar la deriva con la del centro. La corriente se debilita al cruzar la boca y retorna en el interior al 10 % de la velocidad principal (valor de prueba). Salir remando y comprobar que el río vuelve a llevarse el bote. Todavía no hay giro automático del casco ni simulación de obstáculos.

7. **Curvas (listas para probar):** antes del eddy, dejar que la corriente recorra la S sin remar; repetir e intentar cortar la segunda curva con la proa y la remada. Por ahora cambia la dirección del flujo, no su rapidez según la margen. La recta de la bahía sigue siendo la referencia para comparar entradas.

**8 dic 2026 · H0, deriva pasiva:** con **F5 → B → 1**, la amarilla llega a una margen somera y pierde la deriva. Con **T → C** desde esa suelta entra en el eddy largo del primer recodo. En la prueba automática a ×1 quedó unos 79 de 90 segundos dentro de la elipse; la blanca y la rosa pasaron de largo. Próxima lectura en juego: ¿se distinguen la vuelta larga junto a la costa y la boya casi quieta en la orilla? Ver [modelo del río](04-river-model.md).

**9 dic 2026 · H0, reparos en navegación:** el bajo interior ya está activo al abrir la prueba de boyas (**B → T → 1**, sin **C**) y también en el kayak. En la prueba de deriva el casco entró desde aguas arriba, remontó y pudo salir remando. Comparar esa maniobra con la misma entrada en el segundo recodo: ahí interesa sentir la deriva muy lenta sin retorno.

**9 dic 2026 · H0, campo compartido:** «Río navegable» pasa a ser la suelta por defecto. Comparar **F5 → T** (kayak sin remar) con **B → T → 2** (boya blanca). Antes de cualquier contacto, ambos se apartaron juntos unas 7 unidades más que en el control sin bloque. Se conservan los ensayos aislados con **C**. Próxima sesión: pulir la lectura visual sin cambiar esta prueba de deriva.

**10 dic 2026 · H0, casco sin remar:** sin **↑** ni **← / →**, un kayak puesto de costado debería girar hasta quedar a favor de la corriente. Con **↑** el rumbo se mantiene para poder cruzar. La punta retenida por eddy, roca o costa queda para la siguiente prueba.

**10 dic 2026 · H0, pliegue:** sin remar ni girar, si la proa o la popa queda sujeta por un eddy, una estela, una roca o la costa, la corriente debería arrastrar la otra punta y plegar el casco sobre el flujo. En agua libre, sin esa retención, sigue alineándose con la corriente.

**10 dic 2026 · H0, rumbo de costado:** después de remar o girar, el kayak debería quedar un instante con el rumbo que se le dio, incluso de costado. Recién entonces la corriente lo alinea, y lo hace despacio.

**10 dic 2026 · H0, pico de remada:** al mantener **↑**, el primer segundo debería acelerar despacio. Después la velocidad sube hasta un pico y, si se sigue remando, a los 4 o 5 segundos baja.

**10 dic 2026 · H0, giro impreciso:** un toque de **← / →** no debería corregir el rumbo al milímetro. El bote sigue girando un poco al soltar, puede pasarse, y enderezar cuesta. La corriente y la turbulencia harán esto más difícil después.

**21 dic 2026 · H0, kayak animado:** el modelo 3D reemplaza al dibujo por polígonos en el río y en el estudio. Para repetirlo: **F5**, mantener **↑** y soltar. La remada debería seguir el ritmo de la potencia y volver a la deriva al soltar; la física no cambió. En las pruebas automáticas la animación acompaña la fase de la remada. Todavía no probado jugando: si remada y deriva se distinguen a la escala del río. Al volver, empezar por esa lectura y elegir la siguiente instancia del [catálogo](06-character.md#catálogo).

**22 dic 2026 · H0, barrido:** al girar sin remar, el kayakista barre con la hoja del lado contrario. Para repetirlo: **F5**, mantener **←** y después **→**; probar también toques cortos y **↑** a mitad de un giro. La física del giro no cambió. Todavía no probado jugando: si el arco se lee a la escala del río y si los toques cortos se ven cortados.

**22 dic 2026 · H0, modelo refinado:** el bote y el kayakista se rehicieron según `docs/reference`, más saturados y con el kayakista a escala del bote. Las cuatro animaciones se ajustaron a las medidas nuevas; la física no cambió. Para repetirlo: **F5**, remar y girar; **E** para verlo de cerca. Todavía no probado jugando: si la silueta y la pala se leen mejor a la escala del río.

**Prueba de encuadre:** la primera versión se leyó como vista cenital: girar el cauce en pantalla no mostraba altura. La segunda, validada por Adrian, proyecta el suelo en dos ejes a 30° y muestra la cara de la barranca y el lateral del casco.

---

## Física del bote: etapas hasta el vuelco

Acordado el 22 dic 2026. Una etapa por vez, cada una con su pregunta. Las animaciones nuevas esperan hasta el vuelco.

**Criterio general:** maniobras reales con castigo suave. Un error saca al bote de la línea, sin frenarlo en seco. Se puede endurecer más adelante.

| Etapa | Qué cambia | Pregunta que responde |
|-------|------------|-----------------------|
| **1. Corriente en el casco** ← *terminada, 23 dic 2026* | Proa y popa sienten su propia agua y el casco gira al cruzar una *eddyline*. La remada alcanza para ferry y agua suave | ¿Al cruzar una *eddyline* la corriente me gira la proa? |
| 2. Rocas | El choque depende del ángulo, la velocidad y la punta que toca: resbalar, girar alrededor o quedar atravesado. Hoy frena y separa, sin girar el bote | ¿Puedo predecir qué va a pasar antes de chocar? |
| 3. Costa | Contacto con la forma real del bote, roce y poca profundidad. Hoy es un límite a distancia fija del centro | ¿Puedo arrimarme, apoyarme y salir? |
| 4. Remada y agua | Girar cuesta más también por la turbulencia y cada palada empuja en su momento | ¿Siento que remo contra algo? |
| 5. Olas y remolino | Los elementos del tramo que más desestabilizan | ¿Los reconozco antes de entrar? |
| 6. Inclinación | La física calcula cuánto se inclina el casco. Todavía no vuelca | ¿Veo venir el vuelco? |
| 7. Vuelco y roll (H2) | Vuelven las animaciones: apoyo, vuelco y roll | ¿Es tensión y habilidad, no frustración? |

### Aspecto del río

Pedido de Adrian el 23 dic 2026, al terminar la etapa 1: mejorar cómo se ve el río antes de seguir con la física. Estilo ilustrado suave, como el bote. Sólo visual: las olas y los huecos que empujan el bote siguen en la etapa 5.

1. **Agua viva** ← *lista para mirar*: superficie plana y caricaturesca, con pocas marcas que se mueven con la corriente. Una primera versión con vetas transparentes sobre el lecho en relieve se descartó: parecía papel celofán. Las terrazas se conservan, tenues, según la transparencia de cada río (`water_clarity`).
2. **Espuma** ← *primera prueba, lista para mirar (24 dic 2026)*: en *eddylines*, almohadas y slides, más cuanto más fuerte la corriente, y suelta también en corriente suave. Pedido de Adrian: que reemplace de a poco al dibujo de la corriente; hoy va por la mitad (`foam_shift` 0,5). Las lenguas profundas sin obstáculos quedan limpias y oscuras.
3. **Rocas** ← *listas para mirar (24 dic 2026)*: facetadas o redondeadas, nunca en punta; más rocas sobre las terrazas y piedras chicas en las orillas. Costas: propuesta.
4. Paisaje (propuesta).

**Desafío anotado por Adrian:** dibujar lo que sobresale de la superficie (olas, huecos, almohadas). Propuesta: levantar los puntos de la malla del agua, que ya se proyecta en isométrico, y pintar cada cara con pocos tonos planos según su inclinación. Probarlo primero con una sola ola.

**29 dic 2026 · Cierre de la etapa de features.** El río tiene olas, huecos, almohadas, slides, *eddylines*, escalones y costa rocosa, todo con reglas que sirven para otros mapas ([`04-river-model.md`](04-river-model.md)). Adrian los dio por buenos por ahora: alcanzan para un río creíble.  
**Sigue:** cómo afecta cada feature al bote (choque, retención, empuje; caída y vuelco en los huecos grandes; peralte y boof con el slide), movimientos nuevos y otras dinámicas del juego. En paralelo, embellecer el resto de la escena: Adrian dice qué dibujar.

### Corriente contra obstáculos

Forma parte de la etapa 2 (Rocas). Definición en [`04-river-model.md`](04-river-model.md). Orden acordado el 24 dic 2026:

1. **Almohada y slide:** corriente y marcas planas, con dos rocas de prueba.
2. **Lomo, hueco y eddy espumoso** ← *retirados: lomo y hueco el 27 dic 2026; las rocas bajas de cara plana y su eddy espumoso, el 28*: siete rocas bajas de altura fija, casi todas al costado y tres en la lengua. Decide la altura junto con la fuerza de la corriente. Después: que **Q** cambie el nivel y tape o descubra rocas. La inestabilidad queda para más adelante.
3. **Volumen** de los cuatro fenómenos ← *en pausa (27 dic 2026)*: antes hace falta desnivel, ver [Desnivel del río](#desnivel-del-río).

**27 dic 2026 · Hueco con volumen.** Referencia aportada por Adrian: [«15 River Features», de Paddle Education](https://www.youtube.com/watch?v=h7GnKQaKyiE), desde 1:42.  
**Qué se probó:** `HOLE_VOLUME := true` en `river_view.gd`, **F5**, **G** cuatro veces. Pasar remando derecho y después a la deriva. El agua sube lisa y oscura por la roca, cae al valle y choca con un colchón de espuma de borde neto; una franja verdosa (los borbotones) marca hasta dónde el agua vuelve. El kayak sube, cabecea y se inclina con la superficie. El hueco es recto; los demás siguen planos y con las esquinas río arriba.  
**Qué observé:** en capturas fijas, la caída y el colchón se distinguen y el rulo no tapa el fondo, porque ahí el río baja hacia la cámara. Adrian lo jugó: le gustó la inclinación del kayak y el agua acelerada, pero el dibujo se aparta demasiado del resto del mapa.  
**Decisión:** sin consolidar. El código se borró en la limpieza del mismo día. Se rehace sobre escalones con piedras, con los tonos planos y bordes netos del resto.

### Desnivel del río

Acordado el 27 dic 2026, antes de seguir con lomos, huecos y olas. Un laboratorio aparte, recto y casi sin features, compara dos perfiles con el mismo desnivel total.

**27 dic 2026 · Dos pruebas de desnivel** (jugadas).  
**Qué probar:** **F5**, **P**. **1**, pendiente constante; **2**, tres rampas con remansos. **C** cambia hacia dónde corre el río en pantalla, **D** el desnivel, **Z** aleja la cámara. Bajar a la deriva y después remando.  
**Pregunta:** ¿se siente que el río baja, y con cuál de los dos? ¿Se lee en los tres sentidos?  
**Qué observé:** en capturas fijas, la pendiente constante casi no se distingue de un río plano; los escalones se leen en los tres sentidos. Adrian lo jugó: los escalones se sienten mucho mejor y la aceleración de la bajada, bien; las márgenes que se angostaban y abrían en cada rampa se veían raras.  
**Decisión:** escalones para este río. La pendiente constante se guarda para ríos tipo *creek*. Las márgenes no se ondulan.

**28 dic 2026 · Rocas en los escalones** ← *lista para jugar*.  
**Regla (Adrian):** casi siempre hay más rocas cerca de la costa, y una grande arma mejores rápidos que muchas chicas. Sobre el escalón, la que sobresale hace dos slides, lo acentúa y deja un eddy abajo; la que queda al ras pasa a ser parte de la línea, con un lomo leve, y el agua cae detrás.  
**Qué probar:** **F5**, **H**. En el primero, pasar por cada lado de la roca grande y por encima de la que está al ras.  
**Pregunta:** ¿el chorro de los costados se siente? ¿Se distingue la que se puede pasar por encima de la que no?  
**Qué observé:** sin remar, las once largadas de **H** pasan. Con las rocas grandes en el canal de las curvas el kayak quedaba atrapado contra la costa; se corrieron y quedó como regla. Todavía no probado jugando.  
**Falta:** rocas superpuestas que formen conjuntos, y decidir si una roca al ras roza el casco.

**28 dic 2026 · Bajadas y huecos** ← *lista para jugar*.  
**Pedido (Adrian):** las bajadas no van al azar sino entre obstáculos de la misma línea; los huecos detrás de las rocas al ras gustaron mucho y les faltaba espuma y retención; probar alguno fuera de un escalón, con la roca más sumergida.  
**Qué probar:** **F5**, **G** tres veces: roca bien sumergida, roca apenas tapada y escalón con muchas rocas. En cada hueco, pasar remando derecho, a la deriva y de costado.  
**Pregunta:** ¿retiene lo justo? ¿Se nota la diferencia entre la honda y la apenas tapada? ¿La bajada invita a pasar por ahí?  
**Qué observé:** remando derecho por el medio se pasan todos en unos 3 segundos; a la deriva, el más fuerte demora unos 8. Detrás de la roca grande del primer escalón el kayak a la deriva puede quedar en el eddy, no en el hueco.  
**Qué dijo Adrian:** las bajadas están bien ubicadas, pero parecían un cono fijo; tienen que ser apenas más oscuras y fundirse con lo que tienen al lado, con las mismas manchas de la corriente y sólo entre dos rocas que sobresalen (corregido). Los huecos de los escalones se asemejan; los del medio de la corriente se ven planos: la roca se tiene que ver mucho menos (corregido) y la espuma, con volumen. Las bajadas corregidas: «Me gusta!!».  

**28 dic 2026 · Roca de costa** ← *jugada: «se siente perfecto»*.  
**Pedido (Adrian):** una gran roca mitad en la costa y mitad en el río, que ocupe la mitad del cauce y acelere el agua. Después, llevar la idea a cañadones y a rocas más chicas.  
**Qué probar:** **F5**, **G** una vez. Pasar a la deriva, remando, y entrar al eddy de atrás.  
**Pregunta:** ¿se siente que acelera? ¿Es demasiado? ¿La roca se ve parte de la costa?  
**Qué observé:** el agua pasa de unas 75 a unas 125 unidades por segundo en el paso. A la deriva, si se entra por el lado de la roca, el eddy de atrás atrapa el kayak. Para hacer lugar se corrió una roca de 665 a 1235.  
**Qué dijo Adrian:** la aceleración está bien; la roca, «fantástica, se siente perfecto». Pidió usarla de patrón para una costa rocosa.

**28 dic 2026 · Costa rocosa** ← *jugada: «está perfecto»*.  
**Qué probar:** **F5**, **G** dos veces. La recta larga, con rocas en las dos márgenes y las dos de prueba en el medio.  
**Pregunta:** ¿se ve natural? ¿Sobran o faltan rocas? ¿Deja lugar para maniobrar?  
**Qué observé:** remando se pasa siempre; a la deriva, 5 de 6 largadas, y la otra queda detrás de la primera roca del medio.

**28 dic 2026 · Toda roca de la costa se funde** ← *lista para jugar*.  
**Pedido (Adrian):** de ahora en más, cualquier roca de la costa sigue el patrón, sin importar el tamaño.  
**Qué probar:** recorrer el río entero mirando las orillas, sobre todo los escalones.  
**Pregunta:** ¿alguna se ve apoyada o cortada en vez de fundida?  
**Después:** charlar cómo sembrar, para que sea realista o arme el rápido que se quiere.

**28 dic 2026 · Fondo visible en lo somero** ← *listo para mirar*.  
**Pedido (Adrian):** que la primera terraza de profundidad tenga algún grado de visibilidad, por la transparencia del agua.  
**Pregunta:** ¿se ve lo justo, o es mucho o poco? ¿Ayuda a leer por dónde está hondo?  
**Qué dijo Adrian:** la primera versión, con muchas piedras planas, «no está tan mal», pero prefiere menos, más reales y con volumen como el resto. Tiende al realismo y pide que le avisen si se pasa o si afecta el rendimiento.  
**Ahora:** pocas piedras facetadas sobre arena suave. Se arman una sola vez, así que cuestan menos que las planas.

**28 dic 2026 · Espuma con volumen** ← *lista para jugar*.  
**Pedido (Adrian):** probarla en un hueco y, si sale bien, agregarla en varios lugares.  
**Qué probar:** **F5**, **G** dos veces: la roca apenas tapada. Pasar por el medio y quedarse un rato en la espuma.  
**Pregunta:** ¿parece espuma con cuerpo? ¿Se nota que vuelve hacia la roca? ¿Se sigue viendo bien el kayak cuando lo tapa?  
**Qué dijo Adrian:** de la primera versión, «me gusta bastante, pero tiene muchísimo para mejorar». Aprobó cuatro cambios, ya hechos: rueda hacia la roca, es más alta en el medio, choca despareja contra la caída y tapa parte del casco.  
**Qué observé:** en capturas se lee como espuma y el casco queda metido en ella. De la segunda dijo «me empieza a gustar» y pidió bordes más difusos, partículas chicas y trozos que corran río abajo y desaparezcan. Los primeros trozos no le gustaron: se probaron con el deshilachado de la *eddyline* y tampoco; se sacaron, y en su lugar el final de la espuma plana es más orgánico. Pidió llevar el colchón a todos los huecos (hecho). También anotó cómo se tiene que sentir un hueco grande: ver «Huecos», en `04-river-model.md`.

**28 dic 2026 · Forma de los escalones** ← *jugada: «no está tan mal», se sigue con esto*.  
**Por qué:** Adrian pidió que no sean líneas rectas ni se sientan como tres escalones iguales: medialunas proyectadas sobre las costas, sobre la margen amplia en las curvas, y en las rectas algunos cerca y otros lejos.  
**Qué probar:** **F5**, **H** recorre los once. ¿Se leen como un desnivel natural? ¿Las bocas invitan a pasar por ahí?  
**Qué observé:** en capturas fijas ya no parecen una escalera. Todavía no probado jugando.  
**Sigue:** poblarlos de rocas y usar algunos, en pequeña medida, para huecos.

**27 dic 2026 · Limpieza y escalones mínimos en todo el río** ← *superada por la forma nueva*.  
**Por qué:** Adrian notó una ralentización fuerte. En el tramo del escalón, un cuadro tardaba unos 130 ms. Se calculaban siempre los trazos de las boyas, se revisaban todas las rocas seis veces por cuadro y la altura del agua junto al escalón era cara de calcular.  
**Qué salió:** boyas y sus trazos, laboratorio de desnivel, vista **L**, lomos y huecos, rampas largas con su aceleración, dibujo de las terrazas y el kayak viejo en 2D. Las cuatro rocas tapadas también.  
**Qué queda:** la profundidad, sin dibujarse, y la parte hundida de las rocas, visible según `water_clarity`. Adrian: hace falta algún grado de transparencia, porque los bajos se van a llenar de rocas sumergidas y otras que asoman poco.  
**Qué probar:** **F5**, **H** recorre los diez escalones. ¿Va fluido? ¿Los grupos de tres se leen como un rápido suave?  
**Qué observé:** un cuadro tarda unos 2 ms en todo el río. Todavía no probado jugando.

**27 dic 2026 · Escalón mínimo en el río** ← *jugado: «no está mal»*.  
**Qué probar:** **F5**, **H**. El primer salto deja antes de un escalón de 10 cm que cruza entre las rocas de la distancia 5340. Está en `LEDGES` (`river_view.gd`). Escala: el kayak mide 68 unidades y unos 2,7 m, así que 10 cm son 2,5 unidades.  
**Pregunta:** ¿se nota sin parecer una línea pintada? ¿Queda bien entre las rocas?  
**Referencias de Adrian:** [entrar y salir de la corriente](https://www.youtube.com/watch?v=4SjEdoLFLtw) y [giro en S](https://www.youtube.com/watch?v=ERHH35N5AGw). En las imágenes, los desniveles chicos son líneas quebradas entre piedras grandes: agua lisa arriba, espuma abajo y un reparo detrás de cada piedra. Las maniobras quedan para después.  
**Decisión:** un escalón que ocupa todo el ancho no desvía la corriente, que sigue pareja. La encauzan las rocas. Las costas se mantienen isométricas: un plano de tierra y una barranca vertical; las realistas, con playa y ondas, se descartaron.

**27 dic 2026 · Combinaciones y márgenes nuevas** ← *jugada: «no están tan mal»; las costas no gustaron*.  
**Qué probar:** **F5**, **P** (abre en **4**). **H** salta de grupo en grupo: tres cortitos, media luna, diagonal y combinados. **D** cambia la altura de todos; **C**, hacia dónde corre.  
**Pregunta:** ¿qué formas quedan? ¿Los cortitos dejan lugar para piedras? ¿Las márgenes van bien?  
**Qué observé:** en capturas fijas las formas se distinguen en los tres sentidos. Todavía no probado jugando.  
**Alcance (Adrian):** se trabaja la física de clase 1, 2 y 3; nada de saltos grandes (3+ a 6). El desnivel importa mucho más que las terrazas de profundidad, que probablemente se saquen: este recorrido ya va sin ellas. El cabeceo queda como está por ahora.  
**Falta:** piedras para armar huecos y eddies.

**27 dic 2026 · Escalones cortos, sólo en el laboratorio** ← *jugada: «muchísimo mejor, es por acá»*.  
**Por qué:** a Adrian no le gustó cómo se ve la rampa larga del río principal. Propuso marcar el desnivel como las terrazas de profundidad.  
**Qué probar:** **F5**, **P** (**3**). Comparar con **2** y girar con **C**. Cada rampa se parte en cuatro quiebres cortos y desparejos, con cara plana, filo claro y espuma al pie. La velocidad del agua es la misma que en **2**. Cuando el río se aleja, los quiebres son más tendidos para que el agua de arriba no los tape.  
**Qué dijo Adrian:** los desniveles están bien; las terrazas de profundidad se ven raras encima y las márgenes también.  
**Qué observé:** en capturas fijas los quiebres se distinguen en los tres sentidos; donde se aleja son más suaves.

**27 dic 2026 · Escalones en el río principal** ← *jugada; no gustó cómo se ve*.  
**Qué probar:** **F5**, **H** deja antes de cada escalón (son tres). Bajar a la deriva, remando y entrando de costado; intentar remontar.  
**Pregunta:** ¿se sienten parte del río? ¿El remanso de abajo da respiro?  
**Qué observé:** en capturas fijas se integran bien. Las rocas y las pruebas fijas quedaron donde estaban. Todavía no probado jugando.  
**Por definir en la bajada:**

- Si la pendiente empuja por sí misma y cuánto cuesta remontar. Hoy sólo cuenta la velocidad del agua.
- La lengua en V que marca la entrada y las olas donde el chorro llega al remanso.
- Los reparos a los lados del chorro, abajo del escalón.
- Qué pasa al bajar de costado.
- Rocas, lomos y huecos sobre la rampa: hoy no hay ninguna.
- Cuántos escalones, dónde y de qué altura; si **Q** los suaviza.

### Pendientes para la revisión

Anotados el 28 dic 2026 a pedido de Adrian, para revisarlos al terminar con los desniveles. El río de prueba define cómo funciona cada fenómeno; los mapas van a usar esas definiciones. Falta:

- **Cauce, reparos de curva y bahía** ← *resueltos el 29 dic 2026*: el cauce es un dato del mapa (`river_map.gd`) y los reparos salen de la forma de la costa. Las reglas, en [`04-river-model.md`](04-river-model.md). Falta probarlas con un segundo mapa.
- **Desnivel y kayak:** pasa a la etapa del bote, junto con hacia dónde empuja cada feature (Adrian, 29 dic 2026).
- **Conjuntos de rocas** ← *resuelto en parte el 29 dic 2026*: los montones macizos ya existen. Las rocas separadas que actúan juntas, con agua entre ellas, sifones y coladores, quedan para definir.
- **Rocas del fondo:** ya hay rocas sumergidas que arman huecos. Las que sólo se ven en el fondo no existen todavía; hacen falta para poblar los bajos.

### Rocas apoyadas en el lecho

Pedido de Adrian el 24 dic 2026. Antes la parte hundida se dibujaba igual de corta en cualquier profundidad, y en las terrazas media y profunda las rocas parecían flotar. No cambia la corriente, los choques ni la forma visible; sólo algunas rocas chicas se corrieron un poco para no quedar entre dos terrazas.

1. **Proyección** (hecha): contorno a flor de agua y huella en el fondo. La vista **L** se quitó el 27 dic 2026; el dato queda.
2. **Apoyo** ← *listo para mirar*: cada roca baja hasta su fondo; entre dos terrazas, cada parte a la suya.
3. **Forma hundida** ← *lista para mirar*: la mayoría se ensancha hacia el fondo. La primera versión parecía una tapa sobre un cono; ahora cada roca es un solo cuerpo irregular que el agua corta.
4. **Integración:** el tono según la hondura, la espuma por encima y `water_clarity` ya están. Falta decidir si hace falta una sombra en el apoyo.

La altura total de cada roca, desde el fondo, sirve después para lomo y hueco.

### Pruebas fijas

Se repiten al cerrar cada etapa. Si una deja de salir, la etapa no está lista.

- **Entrar y salir de un eddy.** Entrar remando con ángulo a la terraza interior del primer giro grande, soltar, quedar en el agua calma y volver a la corriente. Al entrar, el eddy debería retener la proa mientras la corriente empuja la popa; al salir, la corriente debería llevarse la proa río abajo.
- **Cruzar en ferry.** En la recta del bloque central, apuntar la proa río arriba y en ángulo, y remar. El bote debería pasar de una orilla a la otra bajando mucho menos que a la deriva. Con demasiado ángulo, se baja más. En agua suave, cerca de la orilla, se debería poder remontar despacio.

**22 dic 2026 · Etapa 1.** Antes del cambio, jugado por Adrian: la corriente no giraba la proa y el ferry no salía. Pidió que el arrastre al salir de un eddy sea mucho más fuerte a 90° que a 45° y casi nulo con poco ángulo, y que en agua suave se pueda remontar levemente. Medido sin rocas, antes → después:

| Maniobra | Antes | Después |
|----------|-------|---------|
| Salir del eddy a 20° / 45° / 90°: giro de la proa | 0° / 0° / 0° | 0° / 22° / 71° |
| Entrar al eddy a 90°: giro de la proa río arriba | 0° | 13° |
| Ferry a 30°, cruzando 100 unidades: cuánto baja | 218 | 72 |
| Remontar 8 s en agua suave | retrocede 50 | avanza 73 |
| Remontar 8 s en la vena | retrocede 167 | retrocede 43 |

**23 dic 2026 · Esfuerzo del giro.** Pedido de Adrian al jugar: girar hacia río arriba tiene que costar bastante más que hacia río abajo, con el lado difícil invertido en algún punto del giro. Ahora los primeros 25° contra la corriente tardan entre 2 y 3 veces más que a favor; antes tardaban lo mismo. De paso se corrigió un error de la etapa 1: el casco también se torcía donde la vena cambia de rumbo, sin eddyline. Falta sentirlo jugando.

**23 dic 2026 · Rebotes de velocidad.** Adrian notó saltos de velocidad cerca de eddies y costas. Medido: no venían de la cola, sino de la vena, que cambiaba de dirección en un solo paso en cada unión de tramos; de la costa, que frenaba en seco; y del freno de las *eddylines*, que se encendía y apagaba de golpe. Ahora los tres actúan de a poco. En 243 corridas a la deriva, los saltos por agua, costa y *eddyline* bajaron de 248 a 0. Ferry, remontada y entrada al eddy dan lo mismo; al salir a 70° y 90° la proa cae entre 5° y 8° más a los 2 s. `tests/speed_jumps.gd` lo vigila. **Queda para la etapa 2:** el casco vibra apretado contra una roca, a veces salta, y el agua protegida detrás de cada roca empieza de golpe.

`tests/current_on_hull.gd` repite estas maniobras. Adrian dio por terminada la etapa el 23 dic 2026. La desestabilización al entrar queda anotada para la etapa 6.

---

## Criterios de "prototipo listo"

El sandbox está listo para pasar a **Fase 2 (expandir río)** cuando:

- [ ] Se puede completar el tramo de put-in a put-out.
- [ ] El roll se usa al menos una vez de forma natural (no forzada).
- [ ] El remolín es un obstáculo real, no decorativo.
- [ ] Un playtester entiende dónde ir sin tutorial extenso.
- [ ] Queremos seguir jugando / iterando (señal subjetiva clave).

---

## Preguntas abiertas — resumen

1. **Roll:** input y simplificaciones v0
2. **Nombre y duración** del tramo ficticio
3. **2.5D / 3D parcial** — evaluar en spike si hace falta para agua o rocas

## Notas y decisiones

| Fecha | Decisión / Nota |
|-------|-----------------|
| 2026-09-02 | Creación del documento. Objetivo: sandbox II–III sin logística. |
| 2026-09-02 | **2D isométrico** como base; 2.5D/3D parcial posible más adelante. |
| 2026-09-02 | **Layout del tramo** acordado (put-in → put-out con remolín). |
| 2026-09-02 | **NPC fuera del sandbox** — foco en personaje + físicas del río. |
| 2026-09-02 | Godot pendiente de instalación. |
| 2026-12-22 | **Física antes que animaciones:** no se suman animaciones hasta el vuelco. |
| 2026-12-22 | **Exigencia:** maniobras reales con castigo suave. |
| 2026-12-22 | **Pruebas fijas:** entrar y salir de un eddy, y cruzar en ferry. |
| 2026-12-22 | **Inclinación** como etapa propia, antes del vuelco. |
