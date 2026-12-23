extends RefCounted

# El campo sólo conoce el cauce y los elementos habilitados del mapa. No
# conoce al kayak, al observador ni la tecla con que se armó un ensayo.
const Rock := preload("res://scenes/river_rock.gd")
const BendWater := preload("res://scenes/bend_water.gd")
const Eddy := preload("res://scenes/river_eddy.gd")
const DISCHARGE := [1.0, 1.35, 0.75]
const SHORE_BLEND := 25.0
const STILL_WATER := 4.0
var rocks: Array[Rock] = []
var eddies: Array[Eddy] = []
var bends: BendWater
var bay: Callable
var sections := PackedFloat32Array()
var vertices := PackedVector2Array()
var impacts := PackedInt32Array()


func configure(view, obstacles: Array, terraces: BendWater = null, with_bay := false) -> void:
	rocks.assign(obstacles)
	bends = terraces
	bay = view.bay_shelter if with_bay else Callable()
	eddies.clear()
	if bends:
		eddies.append(bends.eddy)
	# Sección → lateral. INF pide el centro de la franja profunda.
	var axis: Dictionary = view.current_anchors()
	var hits := {}
	for s: float in axis:
		if is_finite(axis[s]):
			hits[s] = true
	for rock in rocks:
		if rock.bypass_side == 0:
			continue
		# El bypass desvía la vena; detrás de la roca queda estela, no una órbita.
		var s := rock.at.x
		var clearance := rock.bypass_side * rock.radius * 1.4
		axis[maxf(0.0, s - 3.0 * rock.radius)] = INF
		axis[s] = rock.at.y + clearance
		axis[minf(view.REACH_LENGTH, s + 2.8 * rock.radius)] = rock.at.y + 0.37 * clearance
		hits[s] = true
	var ordered := axis.keys()
	ordered.sort()
	sections.clear()
	vertices.clear()
	impacts.clear()
	for s: float in ordered:
		var left: float = view.bank_y_at(s, view.FAR_EDGE)
		var right: float = view.bank_y_at(s, view.NEAR_EDGE)
		var y: float = axis[s]
		if is_inf(y):
			var deep: Vector2 = view.Bed.deep_band(view, s, left, right)
			y = (deep.x + deep.y) * 0.5
		if hits.has(s):
			impacts.append(vertices.size())
		sections.append(s)
		vertices.append(view.river_point(s, clampf(y, left + 1, right - 1)))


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
	return hold


func bay_cover(p: Vector2) -> float:
	return float(bay.call(p)) if bay.is_valid() else 0.0


func velocity(view, s: float, y: float) -> Vector2:
	var leg := clampi(sections.bsearch(s, false) - 1, 0, sections.size() - 2)
	var direction := vertices[leg].direction_to(vertices[leg + 1])
	var left: float = view.bank_y_at(s, view.FAR_EDGE)
	var right: float = view.bank_y_at(s, view.NEAR_EDGE)
	var band: Vector2 = view.Bed.deep_band(view, s, left, right)
	var depth: float = view.Bed.section_depth(y, left, right, band)
	var speed: float = view.current_speed * DISCHARGE[view.discharge_index]
	var flow := direction * speed * lerpf(0.65, 1.0, depth / float(view.Bed.DEPTH[-1]))
	var p := Vector2(s, y)
	if bends:
		flow = bends.velocity(view, p, flow, speed)
	var shelter := bay_cover(p)
	for rock in rocks:
		shelter = maxf(shelter, rock.shelter(p))
	if shelter > 0:
		var upstream: Vector2 = -view.base_velocity(s, y).normalized()
		flow = flow.lerp(upstream * speed * view.eddy_return_ratio, shelter)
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


# Paso libre común. Sólo después se resuelven los contactos según la forma
# del objeto: punto flotante o casco orientado. La remada es relativa al agua.
func step(view, p: Vector2, dt: float, propulsion := Vector2.ZERO, uniform := false) -> Vector2:
	var v: Vector2 = view.base_velocity(p.x, p.y) if uniform else velocity(view, p.x, p.y)
	return p + view.river_rate(p, v + propulsion) * dt


func drift(view, p: Vector2, dt: float, uniform := false) -> Vector2:
	var next := step(view, p, dt, Vector2.ZERO, uniform)
	next = wet_point(view, next)
	if uniform:
		return next
	var corrected := false
	for rock in rocks:
		if absf(next.x - rock.at.x) > (rock.radius + 5.0) * 1.6:
			continue
		var center: Vector2 = view.river_point(rock.at.x, rock.at.y)
		for iteration in 3:
			var offset: Vector2 = view.river_point(next.x, next.y) - center
			var distance := offset.length()
			if distance >= rock.radius + 5 - 0.001:
				break
			corrected = true
			var normal := offset / distance if distance > 0 else Vector2.LEFT
			next = wet_point(view, next + view.river_rate(next, normal * (rock.radius + 5 - distance)))
	# Si roca y tierra cierran el paso, conservar el lado de aproximación.
	if corrected:
		for rock in rocks:
			if absf(next.x - rock.at.x) > (rock.radius + 5.0) * 1.6:
				continue
			var center: Vector2 = view.river_point(rock.at.x, rock.at.y)
			if view.river_point(next.x, next.y).distance_to(center) < rock.radius + 4.99:
				return p
	return next


func wet_point(view, p: Vector2) -> Vector2:
	p.y = clampf(p.y, view.bank_y_at(p.x, view.FAR_EDGE) + 0.1, view.bank_y_at(p.x, view.NEAR_EDGE) - 0.1)
	return p
