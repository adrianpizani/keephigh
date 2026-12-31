# Keep High — Hacia la beta

Charla del 29 dic 2026, al cerrar la etapa de features del río. Parte de la [visión](01-first-impressions.md) y dice qué construir, en qué orden y qué dejar para después.

**Cómo leerlo:** *Adrian* es lo que pidió Adrian. *Propuesta* es una idea de Claude que Adrian todavía no confirmó.

## Qué juego es

| Tema | Qué se dijo | De quién |
|------|-------------|----------|
| Ríos | De 6 o 7 rápidos, 10 como máximo, con remadas tranquilas en el medio | Adrian |
| Olas | Son la clave del río. A mayor nivel, más olas: más grandes, cruzadas y que reboten entre sí, sin perder lo que ya se logró | Adrian |
| Grupo | Hasta 2 kayaks más, con rescates y asistencias. No fomentar el kayak solo | Adrian |
| Modos | IA y campaña. Multijugador en algún momento; no entra en la primera beta | Adrian |
| Movimientos | Canteo de los 4 cuadrantes, cabeceos, apoyos mientras se cantea, vuelco, roll, y kayakista separado del bote y del remo | Adrian |
| Trucos | A futuro, acercar la cámara en una ola o un hueco para movimientos más finos | Adrian |
| Campamento y travesía | A futuro, por ríos más tranquilos, para quienes buscan un juego más craftero | Adrian |
| Dos públicos | A quien no rema puede divertirle bajar solo; a quien rema, sumar el rescate | Adrian |
| Siempre acompañado | Para no enseñar a bajar solo: quien empieza va con un guía que lo rescata; quien ya sabe cuida al grupo. La campaña va de rescatado a guía | Propuesta |

## Rendimiento

**Meta (Adrian):** 60 fps en su notebook, sin aceleración extra. Son 16,7 ms por cuadro.

Medido el 29 dic 2026 a pantalla completa (1920 × 1080), con la notebook enchufada:

| Lugar | Intel Iris Xe | NVIDIA MX450 |
|-------|---------------|--------------|
| Olas | 11,4 ms (1 de cada 100 cuadros: 16,7 o más) | 6,6 ms |
| Rocas | 6,8 ms | 4,6 ms |
| Escalón | 6,6 ms | 4,4 ms |
| Olas con 600 árboles de prueba | 14,8 ms | 10,9 ms |
| Carga del río | 8,9 s | 8,9 s |

**Después de alivianar olas y espuma** (Intel, el mismo dibujo): olas 7,1 ms, rocas 5,8 y escalón 5,5. El cuadro más lento de cada 100 tarda 14,3 ms en las olas. Se dibuja sólo el pedazo de río que ve la cámara (`river_pieces.gd`), y los shaders no calculan lo que no se va a ver. Así, un río más largo no encarece cada cuadro por el agua.

**Guardada por las dudas: espuma de calidad baja.** Con `thrift` en 0.66 (`river_foam.gd`), huecos, almohadas y colas de roca llevan un tercio menos de capas. Ahorra de 0,2 a 0,9 ms por cuadro. Adrian la comparó en el juego y no notó la diferencia, pero eligió dejar la de siempre. Puede servir para una opción de gráficos en máquinas más lentas.

- **La referencia es la Intel.** Lo que ande ahí debería andar en muchas más máquinas.
- **Las olas rozaban el límite.** Ya se alivianaron; lo que más cuesta ahora es la espuma con volumen que está en pantalla.
- **La lógica del bote pesa poco:** 1,3 ms. Dos kayaks más sumarían unos 2 ms (estimado).
- **La carga la hace el procesador.** El río de hoy mide unos 270 m. Si crece parejo con el largo, un río completo tardaría cerca de un minuto (estimado, sin medir).
- **Con cuidado:** capas transparentes, niebla, lluvia, reflejos, sombras en movimiento y espuma a pantalla completa.
- **Propuesta:** dejar unos 3 ms libres en el peor lugar del río y mirar el costo de cada mejora antes de aprobarla.

## Orden de trabajo (propuesta)

1. **Olas.** Primero más livianas, buscando que se vean igual; después más grandes, cruzadas y con rebote. Una sola superficie que sume todas las olas, la misma que siente el bote.
2. **Separar el bote de quien lo maneja:** jugador, IA u otra persona. *Hecho:* el casco obedece órdenes, vengan de donde vengan, y cada kayak siente su propia costa (`tests/two_boats.gd`). *Falta, junto con el segundo kayak:* la lista de botes, dibujarlos entre las rocas y la espuma, y a quién sigue la cámara.
3. **Canteo, cabeceo y apoyos**, junto con cómo empuja cada feature al bote. La inclinación pasa a ser física; hoy es sobre todo dibujo.
4. **Vuelco, roll y nado.** Bote, kayakista y remo flotan por separado. *Hecho:* primera versión jugable, del desequilibrio al nado hasta la costa, con energía (`06-character.md`, «Equilibrio y energía»). *Falta:* jugarla, afinar los números y contestar si dan ganas de intentarlo de nuevo. Levantar la proa queda para después: es un movimiento del paso de clase 3 a 4.
5. **Segundo kayak y rescates.**
6. **Ríos largos, IA y campaña.** Preparar el rápido siguiente durante la remada tranquila.

Las mejoras visuales de costa y paisaje pueden ir en el medio, sobre todo en los tramos tranquilos. Adrian dice qué se dibuja.

## Primero una demo, después la beta (propuesta)

| | Demo | Beta |
|---|------|------|
| Ríos | Uno corto, de 3 rápidos | 3: fácil, medio y difícil |
| Grupo | Un compañero | Un compañero |
| Movimientos | Los que pida ese río | Canteo, apoyos, vuelco, roll y nado |
| Rescate | Uno | Uno simple y bien hecho, como tirar la soga |
| Lo demás | Sonido, principio y final | Aprendizaje, controles cómodos, menú, pausa, reintentar, guardar e instalador probado en otras máquinas |

La demo contesta si el juego divierte antes de dibujar muchos mapas. Conviene probarla con gente que rema y con gente que nunca se subió a un kayak.

**Lo más riesgoso:** la IA. Un guía que te rescata es más fácil de hacer que un compañero que se mete en problemas de forma creíble.

## Después de la beta

- Logística: camioneta, amarre de los botes y camino hasta el río. En la [visión](01-first-impressions.md) es parte de cada nivel; Adrian decidió dejarla para después de la beta.
- Multijugador.
- Campaña completa y más ríos.
- Trucos con la cámara cerca.
- Campamento y travesía. *Propuesta:* probarlo en chico, con una noche entre dos días de río.
- Rocas separadas que actúan juntas, sifones y coladores. Sin etapa asignada todavía.

## Lo que falta decidir

- [x] **Nado:** es parte del juego, no el final (Adrian, 30 dic 2026). Se nada a la costa y el compañero trae el bote. En lugar de vidas, energía; sin energía se queda afuera y se vuelve al último remanso: se pierde avance, no se muere.
- [ ] **Planificar un rápido:** parar antes, mirarlo y elegir dónde se ubica el compañero. Bien puesto, saca rápido de un hueco con la soga. *Propuesta*, para cuando exista el compañero.
- [x] **Ritmo:** todo pasaba muy rápido. No era la cámara: más lento da tiempo a entender y disfrutar la maniobra (Adrian, 31 dic 2026). El juego arranca a 0,75 del ritmo real (`PACE`, `river_view.gd`); **T** vuelve al real y **Z** aleja la cámara.
- [ ] **Pantalla de configuración:** ritmo, cámara y ayudas, para después. El juego va hacia un simulador (Adrian).
- [ ] **Slide y boof:** para después, junto con la técnica de boof, que no está definida (Adrian, 31 dic 2026). Lo que pidió: remar con el canto a favor del slide deja boofear y caer en el eddy de la roca; dar el canto a la corriente con el apoyo en la roca estabiliza pero traba, y a la larga puede volcar; el recorrido copia la roca y cae en el eddy, acelerando poco. Hoy cualquier canto da casi lo mismo y el bote pasa de largo. Falta definir qué lado del bote baja en cada caso.
- [ ] **Remada pivote:** girar con la pala apoyada. Hoy apoyando no se gira.
- [ ] **Dificultad:** la visión habla de ríos del I al VI; hoy la física se trabaja para clase 1, 2 y 3. ¿Hasta qué clase llega la beta?
- [ ] **Bajar bien:** la visión pone llegar sano y salvo. ¿Cuenta que llegue todo el grupo? *Propuesta:* sí, antes que el estilo o el tiempo.
- [ ] **Los 4 cuadrantes del canteo:** definir cuáles son y con qué teclas.
