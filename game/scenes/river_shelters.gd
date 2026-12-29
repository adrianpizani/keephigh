extends RefCounted

# Los reparos que deja la forma de la costa, sin que el mapa los pida. La regla es una:
# si la margen se aparta más rápido de lo que el agua puede seguirla, ahí no llega la
# corriente. Pasa del lado de adentro de una curva y donde el cauce se abre en una bahía.
# De golpe, el agua vuelve río arriba; de a poco, apenas se mueve.
const Eddy := preload("res://scenes/river_eddy.gd")
const TIGHT := Vector2(1.9, 2.4) # Radio de la curva, en anchos: hasta acá remonta; desde acá, sólo lento.
const LEAST_TURN := deg_to_rad(20.0) # Una curva más corta no llega a separar el agua.
const RETURN_TURN := deg_to_rad(40.0)
const QUIET_RATIO := 0.045
var pockets: Array[Pocket] = []
var bays: Array[Bay] = []
var eddies: Array[Eddy] = []


# El interior de una curva.
class Pocket extends RefCounted:
	var from: float
	var length: float
	var side: float # -1, margen izquierda.
	var edge: Array
	var eddy: Eddy # Sólo si es cerrada.

	func _init(view, turn) -> void:
		from = turn.from
		length = turn.length
		side = signf(turn.turn)
		edge = view.FAR_EDGE if side < 0.0 else view.NEAR_EDGE
		var middle: float = from + length * 0.47
		var bank: Callable = view.bank_y_at.bind(edge)
		var wide: float = view.bank_y_at(middle, view.NEAR_EDGE) - view.bank_y_at(middle, view.FAR_EDGE)
		if turn.radius / wide > (TIGHT.x + TIGHT.y) * 0.5 or absf(turn.turn) < RETURN_TURN:
			return
		# Cabe el casco en la órbita sin apoyarse en la orilla.
		eddy = Eddy.new(Vector2(middle, float(bank.call(middle)) - side * wide * 0.22), Vector2(length * 0.44, wide * 0.135), 0.16, bank)
		eddy.spin = -side
		eddy.orbit_radius = 0.42

	func covers(s: float, across: float, margin: float) -> bool:
		if signf(across) != side:
			return false
		var t := (s - from) / length
		return t > 0.0 and t < 1.0 + margin / length if eddy else absf(t - 0.5) < 0.6

	func velocity(view, p: Vector2, incoming: Vector2, speed: float) -> Vector2:
		var flow := incoming
		var t := (p.x - from) / length
		if t > 0.0 and t < 1.0:
			var left: float = view.bank_y_at(p.x, view.FAR_EDGE)
			var right: float = view.bank_y_at(p.x, view.NEAR_EDGE)
			var band: Vector2 = view.Bed.deep_band(view, p.x, left, right)
			# La playa de adentro, hasta donde empieza a caer hacia el pozo.
			var shelf: float = view.Bed.MID_START * (band.x - left if side < 0.0 else right - band.y)
			var from_bank := p.y - left if side < 0.0 else right - p.y
			var cover := 1.0 - smoothstep(0.55, 1.0, from_bank / shelf)
			cover *= smoothstep(0.0, 0.2, t) * (1.0 - smoothstep(0.82, 1.0, t))
			# La deriva débil sigue la costa, no el rumbo de la vena, que podría volver
			# a mandar lo que flota hacia el centro.
			flow = incoming.lerp(view.base_velocity(p.x, p.y).normalized() * speed * QUIET_RATIO, cover)
		if eddy and absf(p.x - eddy.center.x) < eddy.axes.x * 1.45:
			flow = eddy.velocity(view, p, flow, speed)
		return flow


# Una margen que se abre y vuelve a cerrarse. El borde va de punta a punta de la boca.
class Bay extends RefCounted:
	const OPENS := 0.12 # Desde qué pendiente el agua deja de seguir a la margen.
	const ABRUPT := Vector2(0.2, 0.5) # Entre estas pendientes pasa de quieta a remontar.
	const SPREAD := 0.03 # Cuánto se abre sola el agua al perder la margen.
	const DEEP := 25.0 # Una entrada menor es sólo una costa despareja.
	const BLEND := 20.0
	const BULGE := 15.0 # El reparo asoma un poco de la boca.
	var from: float
	var to: float
	var side: float
	var start: float # A qué altura del ancho empieza la boca.
	var back := 0.0 # 0, agua quieta; 1, remonta.

	func line(s: float) -> float:
		return start + side * (SPREAD * (s - from) - BULGE)

	func ends(s: float) -> float:
		var ramp := (to - from) * 0.32
		return smoothstep(from, from + ramp, s) * (1.0 - smoothstep(to - ramp, to, s))

	func cover(p: Vector2) -> float:
		if p.x <= from or p.x >= to:
			return 0.0
		return ends(p.x) * smoothstep(-BLEND, BLEND, side * (p.y - line(p.x)))

	# Para dibujar dónde empieza el reparo.
	func eddyline(p: Vector2) -> Dictionary:
		if p.x <= from or p.x >= to:
			return {}
		return {"distance": -side * (p.y - line(p.x)), "strength": ends(p.x) * back, "along": Vector2(1.0, side * SPREAD).normalized()}


func _init(view) -> void:
	for turn in view.course.turns:
		if absf(turn.turn) >= LEAST_TURN:
			var pocket := Pocket.new(view, turn)
			pockets.append(pocket)
			if pocket.eddy:
				eddies.append(pocket.eddy)
	for side: float in [-1.0, 1.0]:
		find_bays(view, side)


func find_bays(view, side: float) -> void:
	var edge: Array = view.FAR_EDGE if side < 0.0 else view.NEAR_EDGE
	var step := 5.0
	var s := 0.0
	while s < view.reach_length - step:
		var here: float = view.bank_y_at(s, edge)
		if side * (view.bank_y_at(s + step, edge) - here) / step < Bay.OPENS:
			s += step
			continue
		var bay := Bay.new()
		bay.side = side
		bay.from = s
		bay.start = here
		var deep := 0.0
		var steep := 0.0
		s += step
		while s < view.reach_length:
			var gap: float = side * (view.bank_y_at(s, edge) - bay.line(s)) - Bay.BULGE
			if gap <= 0.0:
				break
			deep = maxf(deep, gap)
			# Con qué pendiente se abre, medida a lo largo de un casco.
			steep = maxf(steep, side * (view.bank_y_at(s, edge) - view.bank_y_at(maxf(s - 70.0, bay.from), edge)) / 70.0)
			s += step
		bay.to = s
		bay.back = smoothstep(Bay.ABRUPT.x, Bay.ABRUPT.y, steep)
		if deep >= Bay.DEEP:
			bays.append(bay)


func velocity(view, p: Vector2, incoming: Vector2, speed: float) -> Vector2:
	var flow := incoming
	for pocket in pockets:
		if absf(p.x - pocket.from - pocket.length * 0.5) < pocket.length:
			flow = pocket.velocity(view, p, flow, speed)
	return flow


# Cuánto abriga una bahía un punto, y si ahí el agua remonta.
func bay(p: Vector2) -> Vector2:
	var most := Vector2.ZERO
	for place in bays:
		var cover := place.cover(p)
		if cover > most.x:
			most = Vector2(cover, place.back)
	return most


# Adentro de una curva se guarda el agua para el reparo: ahí no se siembran rocas.
func kept_clear(s: float, across: float) -> bool:
	return pockets.any(func(pocket): return pocket.covers(s, across, 60.0))
