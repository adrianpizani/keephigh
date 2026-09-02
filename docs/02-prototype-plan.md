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
| **Motor** | Godot 4.x | Acordado; **pendiente instalación** |
| **Vista** | **2D isométrico** | Punto de partida; algunos elementos podrían ser 3D o 2.5D más adelante — aún no definido |
| **Lenguaje** | GDScript | Iteración rápida; C# solo si hace falta |
| **Física kayak** | `CharacterBody2D` o `RigidBody2D` + fuerzas custom | A evaluar en primera spike |
| **Agua** | Sistema custom (flow field + zonas) | No hay plugin listo para aguas blancas |
| **Arte v0** | Placeholders / primitivas / tiles simples | Estilo Zomboid suavizado → más adelante |
| **Control** | Teclado (PC) | Gamepad en iteración posterior |

### Setup pendiente

- [ ] Instalar Godot 4.x (última estable recomendada)
- [ ] Crear proyecto base Keep High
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
| ← / → o A / D | Remar / girar |
| ↑ o W | Remada fuerte (impulso adelante) |
| ↓ o S | Frenar / backpaddle (opcional v0) |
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
