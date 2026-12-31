# Keep High — First Impressions

> Documento en construcción conjunta. **Estado: visión cerrada** — detalle técnico pasa a `02-prototype-plan.md`.

---

## Visión (Adrian)

El juego tiene que abarcar la realidad de un kayakista de aguas blancas. Tendrá una cierta orientación hacia la simulación, pero no debe perder la diversión ni dejar de ser divertido.

En principio, me gustaría que tuviera **dos etapas bien marcadas**, siempre dentro de un mismo nivel:

1. **Logística** — cargás el bote arriba de la camioneta, lo atás, manejás río arriba y te equipás. Es parte del mapa: en general una ruta o camino paralelo al río, manejando río arriba.
2. **Descenso** — bajás el río hasta el *put out*.

La dificultad de la logística puede acompañar la del nivel, pero no necesariamente con el mismo criterio: puede ser un camino feo, eventos como que se te pincha una goma o se te desatan los botes, o tramos donde haya que portear o rapelar.

Durante el descenso puede haber una situación de rescate: bajarse del kayak para colaborar en el rescate de un compañero o asistir en una situación. **Esa mecánica la dejamos para más adelante**, porque es más complicada.

Habrá **varios niveles**, cada uno un río distinto con su propio mapa. Cada etapa tendrá un **grado según la clasificación del I al VI**.

**Plataforma:** PC inicialmente. A futuro, consola y posiblemente multiplataforma.

La transición de logística a descenso me la imagino en el **mismo mapa** — orgánica, que se sienta parte del mismo deporte. No descarto una pantalla de carga, pero la prioridad es que fluya natural.

El río está bueno que sea **casi siempre igual** en cada nivel (aunque en la realidad, cuando varía el caudal, cambian las condiciones — eso tal vez para el futuro). Por ahora: **río fijo, logística con eventos random**.

Lo que marca la real diferencia en el kayakismo de aguas blancas es la **técnica de roll**: ante un vuelco hay que poder rolar. Puede ser una combinación de teclas, con un margen de error dado por el cansancio o por el nivel del río. Eventualmente me gustaría que hubiera **nados**, para que si bajás con un compañero pueda haber rescates — pero entiendo que eso requiere mecánicas más complejas.

Me lo imagino en **vista isométrica** — logística y descenso, todo en la misma vista.

Ante un vuelco: **tres intentos de roll**; si fallan, **nadas** — y eso es el game over del nivel por ahora. Después lo podemos mejorar.

Estética similar a **Project Zomboid**, pero un poco más suavizada. Muchísimo esfuerzo en las **físicas del agua** y las **features del río** — ahí tiene que estar el corazón del juego.

**Modo campaña:** los niveles se van desbloqueando progresivamente.

La logística y el mapa completo vienen después: primero hay que resolver el río. Crear la física del agua va a ser muchísimo más difícil que una camioneta en un camino — eso hay miles de ejemplos en otros juegos; un río de aguas blancas con física creíble, casi no se ha visto.

**Premisa:** nunca se kayakea solo en el río. Sumar un **compañero NPC** que kayakee a la par o más atrás; la interacción puede ser compleja. Eventualmente, **multijugador** cooperativo.

**Ríos:** estaría buenísimo que sean **reales**, pero requiere mapeo muy detallado. Las primeras versiones serán **ficticias**.

**Objetivo del nivel:** llegar al put out **sano y salvo**. Más adelante: carreras y trucos.

Porteo y rappel quedan para más adelante. El roll será una **combinación de teclas** afectada por factores de la simulación — lo definimos en detalle cuando toque.

**Motor:** **Godot** — gratuito, funciona bien para entornos isométricos. Unity descartado por ser pesado.

---

## Notas y refinamientos

### Enfoque general
- Simulación con alma: fiel a la experiencia real del kayakista, pero priorizando que sea entretenido de jugar.
- Un "nivel" = un río completo: logística + descenso, no etapas sueltas.

### Estructura de un nivel

| Etapa | Qué implica | Estado |
|-------|-------------|--------|
| **Logística** | Camino paralelo al río, río arriba en camioneta; carga, amarre, equiparse; obstáculos y eventos integrados al mapa | Core desde el inicio |
| **Descenso** | Remar el río hasta el put out | Core desde el inicio |
| **Rescate / asistencia** | Salir del kayak, nadar, ayudar a un compañero o resolver una situación | Para más adelante |

### Presentación visual

- **Cámara:** isométrica en todo el nivel — logística y descenso comparten la misma vista.
- **Referencia estética:** *Project Zomboid*, pero más suavizado (menos crudo, más pulido).
- **Prioridad técnica:** físicas del agua y features del río. El agua no es decoración: es el sistema central del juego.

### Compañeros y multijugador

**Premisa:** nunca se baja solo al río — refleja la realidad del kayakismo en aguas blancas.

| Aspecto | Decisión | Notas |
|---------|----------|-------|
| **Compañero NPC** | Deseable desde el descenso | Kayakea a la par o más atrás; interacción limitada al inicio |
| **Interacción NPC** | Compleja — iterar | Rescates, asistencia → fases posteriores |
| **Multijugador** | Horizonte | Cooperativo; cuando el core single player funcione |

En el sandbox inicial el NPC puede ser visual/presente sin mecánicas de interacción; se profundiza cuando entren nado y rescate.

### Objetivo del nivel

- **v1 / campaña:** llegar al **put out sano y salvo**.
- **Futuro:** carreras contra compañeros/NPCs, trucos, puntuación por estilo.

### Ríos y mapas

| Fase | Tipo de río | Notas |
|------|-------------|-------|
| **Primeras versiones** | Ficticios | Diseñados a mano; control total sobre features y dificultad |
| **Futuro** | Reales | Requiere mapeo detallado del cauce; gran valor pero alto costo |

### Descenso — cámara y mecánicas core

**Vuelco, roll y nado (v1)**
- Ante un vuelco → hasta **3 intentos de roll**.
- **Input:** combinación de teclas, afectada por factores de simulación (cansancio, grado del río). Detalle de teclas → doc de prototipo.
- Si fallan los 3 → **nadas** → **game over del nivel** (solución v1; mejorable en iteraciones futuras). *Desde el 30 dic 2026 el nado es parte del juego: ver el roadmap.*
- El roll sigue siendo el diferenciador central: la habilidad que separa al que domina el río del que no.

**Nado y rescate (futuro)**
- En v1 el nado es la consecuencia final del fallo — no gameplay activo prolongado.
- Más adelante: nado como mecánica jugable, rescates con compañero, recuperación del kayak.

| Mecánica | Estado | Notas |
|----------|--------|-------|
| **Roll** | Core v1 | 3 intentos; combinación de teclas + margen de error |
| **Nado (swim)** | v1 básico | Game over tras 3 rolls fallidos; mejorable después |
| **Rescate de compañero** | Futuro | Requiere nado activo + compañeros en el descenso |

### Agua y río — prioridad de desarrollo

El corazón del juego. Sin agua convincente, no hay juego.

- **Físicas del agua:** flujo, remolinos, espuma, interacción con el kayak — tiene que sentirse real y legible.
- **Features del río:** rápidos, pozones, rocas, líneas de descenso, zonas de peligro; cada río con identidad propia.
- Objetivo: que leer el agua sea una habilidad tan importante como ejecutar el roll.

### Etapa de logística

Integrada al gameplay, no como menú aparte. Parte del mismo mapa del nivel.

- **Recorrido:** ruta o camino paralelo al río; se maneja río arriba hasta el put-in.
- **Dificultad:** escala con el nivel, pero con criterios propios:
  - Camino feo / exigente
  - Eventos (ej.: goma pinchada, botes desatados)
  - **Porteo** y **rappel** → para más adelante

### Transición logística → descenso

- **Prioridad:** mismo mapa, transición orgánica — llegar al put-in, equiparse y entrar al río como parte continua de la experiencia.
- **Alternativa aceptable:** pantalla de carga si hace falta técnicamente, siempre que no rompa la sensación de un solo deporte / una sola salida al río.
- Objetivo de sensación: no "dos juegos pegados", sino **una expedición completa**.

### Rejugabilidad y variabilidad

| Elemento | Comportamiento | Notas |
|----------|----------------|-------|
| **Río (descenso)** | Fijo por nivel | Mismo trazado, mismos rápidos; el jugador aprende la línea |
| **Logística** | Eventos random | Goma, botes desatados, etc. — cada run puede ser distinta |
| **Caudal / condiciones** | Futuro | En la realidad el caudal cambia todo; posible expansión posterior |

### Progresión y dificultad
- **Modo campaña:** niveles desbloqueados progresivamente (I → VI).
- Varios niveles = distintos ríos / mapas.
- El descenso usa grado **I–VI** (clasificación internacional de aguas blancas).
- La logística acompaña en dificultad al nivel, pero expresada por el camino, eventos y obstáculos — no necesariamente con la misma escala I–VI.

### Estrategia de prototipo ✅ (acordada)

**El dilema:** desarrollar primero un río Clase I es lógico para la campaña, pero un Clase I casi no tiene features — difícil validar físicas del agua, roll, remolinos, lectura de línea.

**Decisión:** separar "río de desarrollo" de "primer nivel de campaña". Logística y mapa completo se suman cuando el agua funcione.

| Fase | Qué construir | Grado | Para qué sirve |
|------|---------------|-------|----------------|
| **1. Prototipo técnico** | Tramo corto de río "sandbox" | **II–III** | Validar agua, kayak, roll, olas, rocas, remolinos chicos. Sin logística. |
| **2. Expandir** | Mismo río más largo / más features | **II–III** | Iterar hasta que el agua se sienta bien |
| **3. Sumar logística** | Camino paralelo + camioneta + eventos | — | Problema conocido; muchos referentes en otros juegos |
| **4. Primer nivel campaña** | Río completo (logística + descenso) | **I** | Onboarding: manejar, equiparse, remar suave |
| **5. Segundo nivel campaña** | Río completo | **II** | Primer río donde el agua importa de verdad |

**Por qué el río primero, logística después:**
- La física del río es el desafío único del proyecto — casi no existe precedente jugable.
- Camioneta en camino es problema resuelto mil veces (racing, survival, open world).
- Sin agua convincente no hay juego; sin logística todavía hay juego.

**Por qué no arrancar solo con Clase I:**
- No ejercita el roll (casi no volcás).
- No hay remolinos, olas ni líneas que leer.
- Riesgo de construir físicas "planas" que después no sirven para III+.

**Features mínimas para el prototipo técnico (II–III):**
1. Flujo con velocidad variable
2. Olas / rápidos chicos
3. Rocas que desvían y pueden volcar
4. Remolín pequeño (editable: entrar/salir)
5. Pozón / agua más calma entre rápidos (referencia visual de "línea segura")

El Clase I de campaña reutiliza el mismo sistema con menos obstáculos y corriente más suave.

### Plataforma y stack
- **V1 / inicio:** PC.
- **Futuro:** consola, posiblemente multiplataforma.
- **Motor:** Godot (gratuito; buen encaje para isométrico). Unity descartado — demasiado pesado para el proyecto.

### Decisiones cerradas ✅

| Tema | Decisión |
|------|----------|
| Compañeros | NPC en el río desde el descenso; nunca kayakear solo |
| Multijugador | Cooperativo en el horizonte |
| Ríos v1 | Ficticios; reales cuando haya mapeo detallado |
| Objetivo v1 | Put out sano y salvo |
| Objetivo futuro | Carreras, trucos |
| Porteo / rappel | Para más adelante |
| Roll | Combinación de teclas + factores de simulación (detalle → prototipo) |
| Motor | **Godot** — gratuito, isométrico; Unity descartado (pesado) |

### Documentos relacionados

- [`02-prototype-plan.md`](02-prototype-plan.md) — plan del sandbox técnico (en construcción)

