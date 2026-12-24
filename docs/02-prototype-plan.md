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
| **Game over** | 3 rolls fallidos → nado → fin del tramo |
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
5. **3 fallos** → animación de nado → game over del tramo.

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

### Corriente contra obstáculos

Forma parte de la etapa 2 (Rocas). Definición en [`04-river-model.md`](04-river-model.md). Orden acordado el 24 dic 2026:

1. **Almohada y slide:** corriente y marcas planas, con dos rocas de prueba.
2. **Lomo y hueco:** altura de roca, nivel según el caudal, paso por encima y retención.
3. **Volumen** de los cuatro fenómenos.

### Rocas apoyadas en el lecho

Pedido de Adrian el 24 dic 2026. Antes la parte hundida se dibujaba igual de corta en cualquier profundidad, y en las terrazas media y profunda las rocas parecían flotar. No cambia la corriente, los choques ni la forma visible; sólo algunas rocas chicas se corrieron un poco para no quedar entre dos terrazas.

1. **Proyección** (hecha): tecla **L**, contorno a flor de agua y huella en el fondo.
2. **Apoyo** ← *listo para mirar*: cada roca baja hasta su fondo; entre dos terrazas, cada parte a la suya.
3. **Forma hundida** ← *lista para mirar*: la mayoría se ensancha hacia el fondo. La primera versión parecía una tapa sobre un cono; ahora cada roca es un solo cuerpo irregular que el agua corta.
4. **Integración:** el tono según la hondura, la espuma por encima y `water_clarity` ya están. Falta decidir si hace falta una sombra en el apoyo.

La altura total de cada roca, desde el fondo, sirve después para lomo y hueco.

### Pruebas fijas

Se repiten al cerrar cada etapa. Si una deja de salir, la etapa no está lista.

- **Entrar y salir de un eddy.** Entrar remando con ángulo a la terraza interior del primer giro grande, soltar, quedar en el agua calma y volver a la corriente. Al entrar, el eddy debería retener la proa mientras la corriente empuja la popa; al salir, la corriente debería llevarse la proa río abajo.
- **Cruzar en ferry.** En la recta del bloque central (**T**), apuntar la proa río arriba y en ángulo, y remar. El bote debería pasar de una orilla a la otra bajando mucho menos que a la deriva. Con demasiado ángulo, se baja más. En agua suave, cerca de la orilla, se debería poder remontar despacio.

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
