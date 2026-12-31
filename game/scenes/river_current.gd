extends RefCounted

# El campo sólo conoce el cauce y los elementos habilitados del mapa. No
# conoce al kayak ni al observador.
const Rock := preload("res://scenes/river_rock.gd")
const Shelters := preload("res://scenes/river_shelters.gd")
const Eddy := preload("res://scenes/river_eddy.gd")
const DISCHARGE := [1.0, 1.35, 0.75]
const SHORE_BLEND := 25.0
const STILL_WATER := 4.0
# Cuánto desvía la eddyline al agua que entraría en el reparo de una roca.
# 0: nada, es fácil entrar; 1: cerca completa, hay que cruzarla remando fuerte.
const EDDY_FENCE := 0.3
# Cuánto afloja toda la corriente donde la vena se recuesta: ahí hay un pozo, y la misma
# agua por más hondura va más despacio. A lo ancho, lo más rápido sigue siendo afuera.
const POOL := 0.15
# Distancia, a cada lado de una unión de tramos, en que la vena va girando.
const TURN_BLEND := 40.0
# Cuánto del angostamiento se vuelve velocidad. El resto lo toma la hondura: con 1, en
# la mitad del ancho el agua iría al doble.
const SQUEEZE := 0.6
var rocks: Array[Rock] = []
var eddies: Array[Eddy] = []
var holes := [] # Detrás de las rocas tapadas.
var shelters: Shelters
var sections := PackedFloat32Array()
var vertices := PackedVector2Array()
# Almohada y slide en el último punto consultado: los usan el dibujo y el casco.
var struck := Vector2.ZERO
var bounce := Vector2.ZERO # Hacia dónde rebota esa almohada, con su fuerza.
var arriving := Vector2.ZERO # La corriente antes de encontrar rocas o reparos.
var rush := 0.0 # Fuerza de la corriente antes de los obstáculos: 1 en el canal.
# Rocas que pueden influir en cada tramo del río, para no recorrerlas todas.
const STRETCH := 64.0
var by_stretch := {}


func configure(view, obstacles: Array, from_shape: Shelters = null) -> void:
	rocks.assign(obstacles)
	shelters = from_shape
	by_stretch.clear()
	for rock in rocks:
		var from: float = rock.at.x - rock.radius - rock.strike_reach()
		var to: float = rock.at.x + rock.shoulder_x + rock.wake_length() + rock.radius
		for stretch in range(floori(from / STRETCH), floori(to / STRETCH) + 1):
			if not by_stretch.has(stretch):
				by_stretch[stretch] = []
			by_stretch[stretch].append(rock)
	eddies.clear()
	if shelters:
		eddies.assign(shelters.eddies)
	sections.clear()
	vertices.clear()
	var last := roundi(view.reach_length / view.thread.STEP)
	for i in last + 1:
		var s: float = view.reach_length * i / last
		var y: float = view.thread.at(s)
		for rock in rocks:
			if rock.bypass_side != 0:
				y = around(rock, s, y)
		sections.append(s)
		vertices.append(view.river_point(s, clampf(y, view.bank_y_at(s, view.FAR_EDGE) + 1, view.bank_y_at(s, view.NEAR_EDGE) - 1)))


# Una roca grande en el camino desvía la vena hacia un lado; detrás queda estela, no una
# órbita, y la vena vuelve a lo suyo.
func around(rock: Rock, s: float, y: float) -> float:
	var away := (s - rock.at.x) / rock.radius
	var clearance := rock.bypass_side * rock.radius * 1.4
	if away <= -3.0 or away >= 6.0:
		return y
	if away <= 0.0:
		return lerpf(y, rock.at.y + clearance, 1.0 + away / 3.0)
	if away <= 2.8:
		return rock.at.y + clearance * lerpf(1.0, 0.37, away / 2.8)
	return lerpf(rock.at.y + 0.37 * clearance, y, (away - 2.8) / 3.2)


func rocks_near(s: float) -> Array:
	return by_stretch.get(floori(s / STRETCH), [])


func in_return(p: Vector2) -> bool:
	for eddy in eddies:
		if eddy.contains(p):
			return true
	if bay_cover(p) > 0.9:
		return true
	for rock in rocks:
		if rock.shelter(p) > 0.9:
			return true
	return false


# Cuánto retiene el agua un punto, sin saber qué objeto lo consulta.
# Eddy, bahía y estela usan la misma medida: 0 libre, 1 retenido.
func retention(view, p: Vector2) -> float:
	var hold := 0.0
	for eddy in eddies:
		var radial: float = eddy.coordinates(p).length()
		hold = maxf(hold, 1.0 - smoothstep(0.9, 1.4, radial))
	hold = maxf(hold, bay_cover(p))
	for rock in rocks:
		hold = maxf(hold, rock.shelter(p))
	for hole in holes:
		hold = maxf(hold, hole.hold(p))
	return hold


func bay_cover(p: Vector2) -> float:
	return shelters.bay(p).x if shelters else 0.0


# La vena es una línea quebrada. Cerca de cada unión la dirección pasa de un
# tramo al otro de a poco; si no, el bote cambia de velocidad en un solo paso.
func heading_at(leg: int, s: float) -> Vector2:
	var own := vertices[leg].direction_to(vertices[leg + 1])
	var length := sections[leg + 1] - sections[leg]
	var joint := leg if s - sections[leg] < length * 0.5 else leg + 1
	if joint == 0 or joint == sections.size() - 1:
		return own
	var before := vertices[joint - 1].direction_to(vertices[joint])
	var after := vertices[joint].direction_to(vertices[joint + 1])
	var shortest := minf(sections[joint] - sections[joint - 1], sections[joint + 1] - sections[joint])
	var reach := minf(TURN_BLEND, shortest * 0.5)
	return before.rotated(before.angle_to(after) * smoothstep(-reach, reach, s - sections[joint]))


# El mismo caudal por un paso más angosto corre más rápido. Contra la roca que lo
# angosta, fuera del paso, no.
func squeeze(view, p: Vector2, left: float, right: float) -> float:
	var open: Vector2 = view.open_banks(p.x, left, right)
	if is_equal_approx(open.y - open.x, right - left):
		return 1.0
	var inside := smoothstep(open.x - 25.0, open.x + 10.0, p.y) if open.x > left else 1.0
	if open.y < right:
		inside *= smoothstep(open.y + 25.0, open.y - 10.0, p.y)
	return 1.0 + ((right - left) / (open.y - open.x) - 1.0) * SQUEEZE * inside


func velocity(view, s: float, y: float) -> Vector2:
	var leg := clampi(sections.bsearch(s, false) - 1, 0, sections.size() - 2)
	var direction := heading_at(leg, s)
	var left: float = view.bank_y_at(s, view.FAR_EDGE)
	var right: float = view.bank_y_at(s, view.NEAR_EDGE)
	var band: Vector2 = view.Bed.deep_band(view, s, left, right)
	var depth: float = view.Bed.flow_depth(y, left, right, band)
	var speed: float = view.current_speed * DISCHARGE[view.discharge_index]
	var p := Vector2(s, y)
	var squeezed := squeeze(view, p, left, right)
	# En un paso angosto corre parejo de lado a lado: no queda bajo donde frenarse.
	var share := lerpf(lerpf(0.65, 1.0, depth / float(view.Bed.DEPTH[-1])), 1.0, smoothstep(1.0, 1.35, squeezed))
	var flow := direction * speed * share * squeezed
	flow *= 1.0 - POOL * pow(view.thread.lean(s), 2.0) * (1.0 - smoothstep(1.0, 1.2, squeezed)) # En un paso angosto no hay pozo.
	if shelters:
		flow = shelters.velocity(view, p, flow, speed)
	struck = Vector2.ZERO
	bounce = Vector2.ZERO
	arriving = flow
	rush = flow.length() / speed
	var around := rocks_near(s)
	for rock in around:
		if absf(s - rock.at.x) > rock.radius + rock.strike_reach():
			continue
		var hit: Array = rock.strike(view.river_point(s, y) - view.river_point(rock.at.x, rock.at.y), flow, speed)
		flow = hit[0]
		if hit[1] > struck.x:
			bounce = hit[3] * hit[1]
		struck = struck.max(Vector2(hit[1], hit[2]))
	for rock in around:
		var jet: float = rock.jet(p)
		flow *= 1.0 + jet * minf(rock.JET * rock.ledge, 0.4)
		struck.y = maxf(struck.y, jet * 0.8)
	for hole in holes:
		flow = hole.bend(p, flow, direction, speed)
	var cove: Vector2 = shelters.bay(p) if shelters else Vector2.ZERO
	var shelter := cove.x
	var back := cove.y # En una bahía que se abre de a poco el agua queda quieta.
	var upstream: Vector2 = -view.base_velocity(s, y).normalized()
	for rock in around:
		var cover: float = rock.shelter(p)
		if cover <= 0.0:
			continue
		if cover > shelter:
			shelter = cover
			back = 1.0
		# La eddyline funciona como cerca: la corriente resbala a lo largo de ella
		# y no mete en el reparo lo que flota. Remando sí se cruza.
		var inward := upstream.orthogonal() * signf(rock.wake_point(rock.progress(s), 0).y - y)
		flow -= inward * maxf(0.0, flow.dot(inward)) * EDDY_FENCE * smoothstep(0.0, 0.35, cover)
	if shelter > 0:
		flow = flow.lerp(upstream * speed * view.eddy_return_ratio * back, shelter)
	var clearance := minf(y - left, right - y)
	if clearance >= SHORE_BLEND:
		return flow
	# No convertir el empuje hacia tierra en velocidad paralela a la margen.
	var is_left := y - left < right - y
	var edge: Array = view.FAR_EDGE if is_left else view.NEAR_EDGE
	var a: Vector2 = view.river_point(s - 1, view.bank_y_at(s - 1, edge))
	var b: Vector2 = view.river_point(s + 1, view.bank_y_at(s + 1, edge))
	var outward := a.direction_to(b).orthogonal() * (1 if is_left else -1)
	flow -= outward * maxf(0, flow.dot(outward)) * (1 - smoothstep(0, SHORE_BLEND, clearance))
	var shelf: float = view.Bed.MID_START * (band.x - left if is_left else right - band.y)
	var quiet := smoothstep(0.07, 0.18, shelf / (right - left))
	return flow * lerpf(1, smoothstep(STILL_WATER, SHORE_BLEND, clearance), quiet)


# Si cerca de un punto hay alguna roca ancha, de las que arman almohada.
func pillow_near(s: float, reach: float) -> bool:
	for rock in rocks_near(s):
		if rock.breadth > 12.0 and absf(s - rock.at.x) < rock.radius + rock.strike_reach() + reach:
			return true
	return false


# Paso libre común. Sólo después se resuelven los contactos según la forma
# del objeto: punto flotante o casco orientado. La remada es relativa al agua.
func step(view, p: Vector2, dt: float, propulsion := Vector2.ZERO) -> Vector2:
	return p + view.river_rate(p, velocity(view, p.x, p.y) + propulsion) * dt


# Un punto que flota, sin casco: quien nada, y el testigo de las pruebas.
func drift(view, p: Vector2, dt: float, propulsion := Vector2.ZERO) -> Vector2:
	var next := step(view, p, dt, propulsion)
	next = wet_point(view, next)
	var corrected := false
	for rock in rocks:
		if absf(next.x - rock.at.x) > (rock.radius + 5.0) * 1.6:
			continue
		var center: Vector2 = view.river_point(rock.at.x, rock.at.y)
		for iteration in 3:
			var offset: Vector2 = view.river_point(next.x, next.y) - center
			var touch: Array = rock.contact(offset)
			if touch[0] >= 5 - 0.001:
				break
			corrected = true
			next = wet_point(view, next + view.river_rate(next, touch[1] * (5 - touch[0])))
	# Si roca y tierra cierran el paso, conservar el lado de aproximación.
	if corrected:
		for rock in rocks:
			if absf(next.x - rock.at.x) > (rock.radius + 5.0) * 1.6:
				continue
			var center: Vector2 = view.river_point(rock.at.x, rock.at.y)
			if rock.contact(view.river_point(next.x, next.y) - center)[0] < 4.99:
				return p
	return next


func wet_point(view, p: Vector2) -> Vector2:
	p.y = clampf(p.y, view.bank_y_at(p.x, view.FAR_EDGE) + 0.1, view.bank_y_at(p.x, view.NEAR_EDGE) - 0.1)
	return p
