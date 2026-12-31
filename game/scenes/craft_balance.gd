extends RefCounted

# Equilibrio y energía: qué inclina al kayak, qué lo salva y cuánto cansa. Primera versión:
# los números son para empezar a jugar y todos los que hay que afinar están acá arriba.
#
# El agua «pide» una inclinación (`demand`): 0, nada; 1, vuelca si dura. El kayak va hacia
# ella con un poco de demora (`tilt`), y al llegar a 1 se da vuelta.
#
# Regla de la corriente: el bote cae hacia el lado de donde viene el agua que lo golpea.
# Así, al cruzar una eddyline o quedar contra una roca, se cantea río abajo.
#
# Regla del canteo (Adrian): cantear hacia donde viene el agua desequilibra siempre, aunque
# nada más lo esté volcando, porque el agua se empieza a montar en el bote (`mounted`).

# --- Qué lo desequilibra
const CURRENT_FREE := 14.0 # Agua de costado, en unidades por segundo, que no molesta.
const CURRENT_FULL := 40.0 # Y cuánta más hace falta para volcar.
const CARRY_TIME := 0.7 # Segundos que el bote conserva la velocidad que traía.
const WAVE_TIP := 2.8 # Por cuánto cuenta la pendiente del agua de lado a lado del casco.
const HOLE_TIP := 3.0 # Un hueco a fondo, con el bote de costado.
const HOLE_GROWS := 1.1 # Arriba de 1, los chicos vuelcan mucho menos que los grandes.
const PILLOW := "almohada"
const HOLE := "hueco"
const HOLE_TURN := 1.6 # Con qué rapidez lo pone de costado, en radianes por segundo.
const PILLOW_TIP := 3.0 # Una almohada entera, con el bote de costado: levanta el lado de la roca.
const DEMAND_LIMIT := 2.0
const MOUNT_TIP := 1.2 # El agua montada del todo, por cantear hacia donde viene.
const MOUNT_TIME := 1.6 # Segundos que tarda en montarse.
const MOUNT_DRAIN := 0.6 # Y en irse cuando deja de cantear así.
const MOUNT_FULL := 45.0 # Con cuánta agua de costado se monta del todo.
const MOUNT_DRIFT := 0.6 # A la deriva también cuenta la corriente que lo lleva, en esta parte.
# --- Cómo responde
const QUICKNESS := 2.4 # Más alto, cae antes y se endereza antes.
const DAMPING := 0.75 # Cerca de 0 se bambolea; en 1, no.
const HEEL := 38.0 # Grados que se inclina justo antes de volcar.
const WOBBLE := 0.45 # Desde dónde se ve al kayakista peleándola.
# --- Qué lo salva: cuánto descuenta de lo que pide el agua
const EDGE_HELPS := 0.85 # Canteo a fondo, hacia el lado contrario al que cae.
const EDGE_HURTS := 0.5 # Y lo que empeora si se cantea hacia donde cae.
const LOW_BRACE := 0.95 # Los apoyos, en cambio, van del lado al que cae.
const HIGH_BRACE := 1.5
# Sobre la espuma el apoyo va al revés, con el canto de la corriente levantado: en una
# almohada, hacia la roca; en un hueco, río abajo (Adrian). Así se suma al canteo.
const ON_FOAM := 0.15 # Desde cuánta almohada o cuánto hueco.
const LOW_IN_HOLE := 0.1 # En un hueco el apoyo bajo casi no agrega nada.
const TIRED := 0.55 # Sin energía, canteo y apoyos valen esta parte.
# --- Energía: de 0 a 1. Por segundo, salvo el roll
const COST_LOW_BRACE := 0.03
const COST_HIGH_BRACE := 0.08
const COST_ROLL := 0.1
const COST_UNDER := 0.03
const COST_FLOAT := 0.015
const COST_SWIM := 0.035
const COST_HELD := 0.12 # Nadando adentro de un hueco.
const REST := 0.12 # Lo que recupera en agua quieta.
const REST_MOVING := 0.008 # Y a la deriva, si no hace fuerza.
const STILL := 24.0 # Hasta esta velocidad el agua cuenta como quieta.
const REST_TO_SAVE := 1.5 # Segundos en agua quieta para que quede como punto de regreso.
# --- Roll: una marca va y viene; hay que apretar cuando pasa por el medio
const ATTEMPTS := 3
const SWING_TIME := 1.3 # Segundos que tarda en ir y volver.
const MARGIN := Vector2(0.09, 0.24) # Ancho de la zona buena, a cada lado: agotado y entero.
const ROUGH := 0.45 # Lo que la angosta un hueco o una rompiente.
const READY := 0.5 # Segundos boca abajo antes de poder intentarlo.
const GRACE := 1.0 # Segundos después del roll en que el agua no lo vuelve a volcar.

var steady := false # No se desequilibra nunca. Para medir el agua sola en las pruebas.
var tilt := 0.0 # Negativo, cae hacia la izquierda.
var tilt_rate := 0.0
var demand := 0.0
var cause := "" # Lo que más lo empuja hacia el lado al que cae.
var in_hole := 0.0 # Cuánto lo agarra un hueco.
var mounted := 0.0 # Agua montada en el bote: de -1 (por la izquierda) a 1.
var energy := 1.0
var attempts := ATTEMPTS
var swing := 0.0 # Fase de la marca del roll.
var grace := 0.0
var carried := Vector2.ZERO
var fresh := true # Recién puesto en el agua: todavía no trae velocidad.
var rested := 0.0
var haven := Vector3.INF # Último remanso donde descansó: lugar y rumbo.


# Vuelve a estar derecho. La energía y el último remanso quedan.
func settle() -> void:
	tilt = 0.0
	tilt_rate = 0.0
	demand = 0.0
	cause = ""
	mounted = 0.0
	in_hole = 0.0
	fresh = true
	rested = 0.0
	grace = GRACE


func spend(amount: float) -> void:
	energy = clampf(energy - amount, 0.0, 1.0)


# `water` es la corriente que tuvo el casco en este paso; `moved`, su velocidad sin contar
# la remada ni el empuje de las olas.
func advance(view, hull, water: Vector2, moved: Vector2, delta: float) -> void:
	if steady:
		return
	if fresh:
		carried = moved
		fresh = false
	carried = carried.lerp(moved, 1.0 - exp(-delta / CARRY_TIME))
	grace = maxf(0.0, grace - delta)
	demand = compensate(hull, ask(view, hull, water, delta) if grace <= 0.0 else 0.0)
	tilt_rate += ((demand - tilt) * QUICKNESS - 2.0 * DAMPING * tilt_rate) * QUICKNESS * delta
	tilt += tilt_rate * delta
	rest(hull, water, delta)


func ask(view, hull, water: Vector2, delta: float) -> float:
	var beside: Vector2 = hull.starboard()
	var held: float = hole_at(view, hull)
	in_hole = held
	# En un hueco o una almohada mandan ellos, no la corriente de la superficie.
	var open: float = (1.0 - minf(1.0, held * 2.0)) * (1.0 - minf(1.0, hull.cushion.length() * 2.0))
	var side_water: float = (carried - water).dot(beside) * open
	var pillow: float = hull.cushion.dot(beside) # Hacia el lado contrario a la roca.
	var current := signf(side_water) * maxf(0.0, absf(side_water) - CURRENT_FREE) / CURRENT_FULL
	var wave: float = (level(view, hull, -beside) - level(view, hull, beside)) / (hull.HALF_BEAM * 2.0) * WAVE_TIP
	var upstream: float = -Vector2.from_angle(view.bend_angle(hull.downstream)).dot(beside) # Qué costado mira río arriba.
	var hole: float = upstream * pow(held, HOLE_GROWS) * HOLE_TIP
	# De qué costado viene el agua. En un hueco, la que cae; en una almohada, la que choca.
	var arriving: float = current * CURRENT_FULL * 2.0 - water.dot(beside) * MOUNT_DRIFT * open + (upstream * minf(1.0, held * 2.0) + pillow * 2.0) * MOUNT_FULL
	mount(hull, arriving, delta)
	var asked := clampf(current + wave + hole + pillow * PILLOW_TIP + mounted * MOUNT_TIP, -DEMAND_LIMIT, DEMAND_LIMIT)
	var side := "corriente de costado"
	if hull.touching:
		side = "contra una roca"
	elif hull.foam_hold > 0.3:
		side = "rompiente de costado"
	# La pendiente del agua en un hueco o una almohada es de ellos, no de una ola.
	var slope := "ola de costado"
	if on_foam(hull):
		slope = HOLE if held > hull.cushion.length() else PILLOW
	var pushes := {side: current, slope: wave, "canteaste contra la corriente": mounted * MOUNT_TIP}
	pushes[HOLE] = pushes.get(HOLE, 0.0) + hole
	pushes[PILLOW] = pushes.get(PILLOW, 0.0) + pillow * PILLOW_TIP
	name_cause(asked, pushes)
	return asked


# Cantear hacia donde viene el agua la deja subirse al bote. Con la pala apoyada no, salvo que esté del
# lado equivocado de la espuma.
func mount(hull, arriving: float, delta: float) -> void:
	var wanted := 0.0
	if hull.edge * arriving > 0.0 and (not hull.bracing() or on_foam(hull)):
		wanted = hull.edge * minf(1.0, absf(arriving) / MOUNT_FULL)
	var growing := absf(wanted) > absf(mounted) and wanted * mounted >= 0.0
	mounted = move_toward(mounted, wanted, delta / (MOUNT_TIME if growing else MOUNT_DRAIN))


# La causa es la que empuja hacia donde cae; si ninguna empuja, queda la última.
func name_cause(asked: float, pushes: Dictionary) -> void:
	var falling := signf(tilt) if absf(tilt) > 0.15 else signf(asked)
	var most := 0.1
	for push in pushes:
		if pushes[push] * falling > most:
			most = pushes[push] * falling
			cause = push


func level(view, hull, way: Vector2) -> float:
	var at: Vector2 = hull.river_near(view, hull.position(view) + way * hull.HALF_BEAM)
	return view.slope.level(fposmod(at.x, view.reach_length), at.y)


func hole_at(view, hull) -> float:
	var most := 0.0
	for hole in view.water.holes:
		most = maxf(most, hole.grab(Vector2(hull.downstream, hull.cross_stream)))
	return most


# Cantear sirve hacia el lado contrario al que cae; el apoyo, del mismo lado. Salvo sobre
# la espuma de un hueco o una almohada: ahí la pala se apoya en ella.
func compensate(hull, asked: float) -> float:
	var strength := lerpf(TIRED, 1.0, energy)
	var falling := signf(tilt) if absf(tilt) > 0.15 else signf(asked)
	if is_zero_approx(asked) or is_zero_approx(hull.edge):
		return asked
	var brace: float = HIGH_BRACE if hull.orders.high_brace else LOW_BRACE
	if hull.bracing() and on_foam(hull):
		if hull.edge * asked > 0.0: # Hacia la corriente no hay de dónde agarrarse.
			return asked
		if in_hole > ON_FOAM and not hull.orders.high_brace:
			brace = LOW_IN_HOLE
		return move_toward(asked, 0.0, (EDGE_HELPS + brace) * strength * absf(hull.edge))
	if hull.bracing() and hull.edge * falling > 0.0:
		if asked * falling < 0.0: # El agua ya lo está enderezando.
			return asked
		return move_toward(asked, 0.0, brace * strength * absf(hull.edge))
	if hull.edge * asked < 0.0:
		return move_toward(asked, 0.0, EDGE_HELPS * strength * absf(hull.edge))
	return asked + hull.edge * EDGE_HURTS * minf(1.0, absf(asked))


func on_foam(hull) -> bool:
	return in_hole > ON_FOAM or hull.cushion.length() > ON_FOAM


func rest(hull, water: Vector2, delta: float) -> void:
	var still: bool = water.length() < STILL
	if hull.bracing():
		spend((COST_HIGH_BRACE if hull.orders.high_brace else COST_LOW_BRACE) * delta)
	elif not hull.orders.paddle:
		spend(-(REST if still else REST_MOVING) * delta)
	rested = rested + delta if still and not hull.touching else 0.0
	if rested > REST_TO_SAVE:
		haven = Vector3(hull.downstream, hull.cross_stream, hull.heading)


# Un hueco lo pone de costado. Cuánto gira en este paso.
func hole_turn(view, hull, delta: float) -> float:
	if steady:
		return 0.0
	var held: float = hole_at(view, hull)
	if held < 0.1:
		return 0.0
	var angle: float = wrapf(hull.heading - view.bend_angle(hull.downstream), -PI, PI)
	return (1.0 if sin(angle) >= 0.0 else -1.0) * cos(angle) * held * HOLE_TURN * delta


func swing_at() -> float:
	return sin(swing)


# Boca abajo. Devuelve qué sigue, o vacío si todavía espera.
func under(view, hull, delta: float) -> StringName:
	spend(COST_UNDER * delta)
	swing = fposmod(swing + delta / SWING_TIME * TAU, TAU)
	if hull.orders.bail or attempts <= 0 or energy <= 0.0:
		return &"saliendo"
	if not hull.orders.roll or hull.capsize.time < READY:
		return &""
	var good := absf(swing_at()) <= roll_margin(view, hull)
	spend(COST_ROLL)
	attempts -= 1
	return &"roll" if good else &"roll_fallido"


func roll_margin(view, hull) -> float:
	var rough: float = maxf(hole_at(view, hull), hull.foam_hold)
	return lerpf(MARGIN.x, MARGIN.y, energy) * (1.0 - ROUGH * rough)
