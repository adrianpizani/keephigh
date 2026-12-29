@tool
extends RefCounted

# La vena: por dónde va lo fuerte de la corriente. Sigue derecho con el rumbo que trae
# hasta que una margen la dobla; entonces va pegada a esa margen mientras dure la curva.
# Al salir vuelve de a poco al medio: no busca la costa interna de la curva siguiente.
# Dónde choca sale de la forma del cauce. El pozo se cava donde ella se recuesta.
const STEP := 10.0
const MARGIN := 0.1 # Hasta qué distancia de la margen llega, en anchos.
const SETTLE := 420.0 # En cuánto camino vuelve al medio, en una recta.
const STEER := 160.0 # En cuánto camino toma ese rumbo.
const SOFT := 4 # Pasos, a cada lado, en que reparte un cambio de rumbo.
var lateral := PackedFloat32Array()
var leaning := PackedFloat32Array() # -1 contra la izquierda, 0 en el medio, 1 contra la derecha.
var length: float
var pace: float


func _init(view) -> void:
	length = view.reach_length
	var count := roundi(length / STEP)
	pace = length / count
	var y := 0.0
	var going: Vector2 = view.course.tangent(0.0)
	var raw := PackedFloat32Array()
	raw.resize(count)
	for lap in 2: # El tramo se repite: la segunda vuelta empieza como terminó la primera.
		for i in count:
			var s := i * pace
			var open := banks(view, s)
			var room := (open.y - open.x) * MARGIN
			var held := clampf(y, open.x + room, open.y - room)
			if held != y or lap + i == 0:
				# La margen la dobla. Sólo si la empujaba: si se aparta, sigue derecho.
				var side := signf(y - held)
				y = held
				var after := banks(view, s + pace)
				var edge := open.x if side < 0.0 else open.y
				var next := after.x if side < 0.0 else after.y
				if side:
					going = (view.river_point(s, edge) as Vector2).direction_to(view.river_point(s + pace, next))
			raw[i] = y
			var straight := 1.0 - smoothstep(0.0003, 0.001, absf(view.course.bending(s)))
			if straight > 0.0:
				var back := ((open.x + open.y) * 0.5 - y) / SETTLE
				var wish: Vector2 = view.river_point(s, y).direction_to(view.river_point(s + 1.0, y + back))
				going = going.rotated(going.angle_to(wish) * straight * pace / STEER)
			var rate: Vector2 = view.river_rate(Vector2(s, y), going)
			y += rate.y / maxf(rate.x, 0.2) * pace
		# Rumbo relativo: al empezar otra vuelta el cauce mira igual que al principio.
		going = going.rotated(angle_difference(view.course.angle(length), view.course.angle(0.0)))
	for pass_by in 2:
		raw = soften(raw)
	lateral = raw
	for i in count:
		var open := banks(view, i * pace)
		var reach := (open.y - open.x) * (0.5 - MARGIN)
		leaning.append(clampf((lateral[i] - (open.x + open.y) * 0.5) / reach, -1.0, 1.0))


static func banks(view, s: float) -> Vector2:
	return view.open_banks(fposmod(s, view.reach_length), view.bank_y_at(s, view.FAR_EDGE), view.bank_y_at(s, view.NEAR_EDGE))


static func soften(values: PackedFloat32Array) -> PackedFloat32Array:
	var smooth := PackedFloat32Array()
	for i in values.size():
		var total := 0.0
		for k in range(-SOFT, SOFT + 1):
			total += values[posmod(i + k, values.size())]
		smooth.append(total / (SOFT * 2 + 1))
	return smooth


func read(values: PackedFloat32Array, s: float) -> float:
	var place := fposmod(s, length) / pace
	var i := floori(place)
	return lerpf(values[i % values.size()], values[(i + 1) % values.size()], place - i)


func at(s: float) -> float:
	return read(lateral, s)


func lean(s: float) -> float:
	return read(leaning, s)
