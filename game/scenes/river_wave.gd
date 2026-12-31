@tool
extends RefCounted

# Una tanda de olas quietas: el agua pasa por adentro y ellas no se mueven. Se arma
# donde un chorro rápido se frena, como a la salida de un paso angosto. Sale de la
# corriente: el alto, de la velocidad que pierde; el largo, de la que lleva; y el
# recorrido, de por dónde corre. La primera es la más alta. Mueve la altura
# del agua, y la espuma de las que rompen frena al kayak.
const METER := 25.0 # Unidades por metro: el kayak mide 2,7 m.
const GRAVITY := 9.8 * METER
const STRETCH := 0.24 # Una ola de río es más corta que una de agua honda a esa velocidad.
const LIFT := 0.95 # Qué parte de la velocidad perdida se vuelve alto; el resto se va en remolinos.
const FADE := 0.8 # Cuánto queda del alto de una ola a la siguiente.
const PACE := 2.1 # Con qué rapidez se arma y se deshace una ola.
const COUNT := 5
const TROUGH := 0.35 # Qué parte del alto baja el valle; el resto sube la cresta.
const GRID := 5.0
const SPACING := 3.95 # Largo por cada unidad de alto: tan empinadas como a la salida de un paso.
const WIDTH := 62.0
const WANDER := 0.30 # Igual que en `river_wave.gdshaderinc`.
const NOISE_SIZE := 256
const DROPS := 170 # Gotas por ola.
const WIDE := 2.0 # Hasta dónde llegan las olitas de alrededor, en medios anchos.
const FOAM_GRID := 7.0 # La espuma va en muchas capas: con menos detalle alcanza.
const LAYERS := 10 # Capas de la espuma.
const THICK := 15.0 # Alto de la espuma en la ola más empinada: `thick`, en `river_wave_foam.gdshader`.
const PILE := 1.3 # Hasta dónde llegan las capas, en altos de espuma. Igual que en ese shader.
const LEG := 8.0
var start: float
var finish: float
var half: float # Medio ancho.
var length: float # De cresta a cresta.
var now := 0.0 # Reloj del agua: lo mueve `river_surface.gd`.
var tall: float # De valle a cresta, la primera.
var path := PackedFloat32Array() # Por dónde va el medio de la tanda, cada `LEG`.
var count := COUNT
var place: Callable # De río a mundo.
static var noise := PackedByteArray() # Lo deja `river_surface.gd`.
var stones := [] # Rocas en el camino: junto a ellas no hay ola.


# La tanda que se arma a la salida del paso que deja una roca de costa.
static func after(view, field, rock) -> RefCounted:
	var tip: float = rock.at.x + rock.shoulder_x
	var bank: float = view.bank_y_at(tip, view.NEAR_EDGE if rock.rooted < 0 else view.FAR_EDGE)
	var edge: float = rock.at.y + (rock.shoulders.y if rock.rooted < 0 else rock.shoulders.x)
	var wide := absf(bank - edge)
	var from := tip + wide * 0.35
	var fast := jet(view, field, tip + wide * 0.15).y
	var slow := 0.0 # Lo que lleva cuando ya se abrió.
	for k in 5:
		slow += jet(view, field, from + 200.0 + k * 40.0).y / 5.0
	var high := maxf(0.0, fast * fast - slow * slow) / (2.0 * GRAVITY) * LIFT
	return new(view, field, from, high, TAU * fast * fast / GRAVITY * STRETCH, wide * 0.4, COUNT)


# La que pide el mapa en agua abierta (`WAVES`, en `river_view.gd`): dónde, qué alto y
# cuántas olas. El largo sale del alto y el recorrido, de por dónde deriva lo que flota.
static func placed(view, field, data: Array) -> RefCounted:
	return new(view, field, data[0].x, data[1], data[1] * SPACING, WIDTH, data[2], data[0].y)


func _init(view, field, from: float, high: float, crest_to_crest: float, wide: float, waves: int, entry := INF) -> void:
	start = from
	tall = high
	length = crest_to_crest
	half = wide
	count = waves
	finish = start + length * count
	place = view.river_point
	var raw := []
	var afloat := Vector2(start, entry)
	for k in ceili((finish - start) / LEG) + 2:
		if is_inf(entry):
			raw.append(jet(view, field, start + k * LEG).x)
			continue
		while afloat.x < start + k * LEG:
			var last := afloat.x
			afloat = field.step(view, afloat, 0.05)
			if afloat.x <= last: # Contra una roca: sigue derecho.
				afloat.x = last + 1.0
		raw.append(afloat.y)
	for k in raw.size(): # Sin quiebres: el promedio de los vecinos.
		var near := raw.slice(maxi(0, k - 5), k + 6)
		var mean: float = near.reduce(func(a, b): return a + b) / near.size()
		var here := start + k * LEG # Sin subirse a la costa.
		path.append(clampf(mean, view.bank_y_at(here, view.FAR_EDGE) + half * 0.9, view.bank_y_at(here, view.NEAR_EDGE) - half * 0.9))
	for other in view.rocks:
		if other.at.x > start - 60.0 and other.at.x < finish + length + 60.0:
			stones.append(other)


# El chorro en una sección: por dónde va y qué velocidad lleva.
static func jet(view, field, s: float) -> Vector2:
	var left: float = view.bank_y_at(s, view.FAR_EDGE)
	var right: float = view.bank_y_at(s, view.NEAR_EDGE)
	var weight := 0.0
	var place := 0.0
	var speeds := []
	for i in range(1, 40):
		var y := lerpf(left, right, i / 40.0)
		if view.rocks.any(func(rock): return rock.at.distance_to(Vector2(s, y)) < rock.radius + 6.0):
			continue
		var speed := maxf(0.0, field.velocity(view, s, y).dot(view.base_velocity(s, y).normalized()))
		speeds.append(speed)
		weight += pow(speed, 6.0)
		place += y * pow(speed, 6.0)
	speeds.sort()
	# La del medio: el máximo puede ser un hilo junto a una roca, que no es el chorro.
	return Vector2(place / maxf(weight, 0.001), speeds[int(speeds.size() * 0.5)])


func middle(s: float) -> float:
	var place := clampf((s - start) / LEG, 0.0, path.size() - 1.001)
	return lerpf(path[floori(place)], path[floori(place) + 1], fposmod(place, 1.0))


# Cuánta ola hay en un punto, de 0 a 1.
func strength(s: float, y: float) -> float:
	if s <= start or s >= finish:
		return 0.0
	var away := absf(y - middle(s)) / half
	if away >= 1.0:
		return 0.0
	var along := (s - start) / length
	var most := smoothstep(0.0, 0.6, along) * pow(FADE, maxf(0.0, along - 1.0)) * smoothstep(count, count - 1.2, along)
	most *= pow(1.0 - away, 0.75) * smoothstep(1.0, 0.8, away) # De frente también es un triángulo.
	for rock in stones:
		most *= smoothstep(0.0, 30.0, rock.at.distance_to(Vector2(s, y)) - rock.radius)
	return most


# Cuántas olitas sueltas hay alrededor: rodean la tanda y se pierden en el río.
func around(view, s: float, y: float) -> float:
	var along := (s - start) / length
	var most := smoothstep(-0.7, 0.3, along) * smoothstep(count + 1.0, count - 1.0, along)
	most *= smoothstep(WIDE, 0.9, absf(y - middle(s)) / half)
	most *= smoothstep(12.0, 45.0, minf(y - view.bank_y_at(s, view.FAR_EDGE), view.bank_y_at(s, view.NEAR_EDGE) - y))
	for riser in view.slope.risers: # El escalón que sigue tiene su propia agua.
		if riser.at > start:
			most *= smoothstep(8.0, 45.0, riser.at - s)
	for rock in stones + view.headlands:
		most *= smoothstep(4.0, 34.0, rock.surface_from(Vector2(s, y) - rock.at)[0])
	return most


# La forma viva. Cada ola crece y se para corriéndose río arriba, rompe, cae hacia río
# abajo y se vuelve a armar, a su propio tiempo y no toda a la vez. La misma cuenta está
# en `river_wave.gdshader`, que le suma los bultos de agua que la atraviesan.
# Devuelve la cresta (1 en el filo de una ola normal, 0 en el valle), de qué lado del filo
# está el punto (negativo, río arriba) y cuánto rompe.
func form(s: float, y: float) -> Vector3:
	var u := (y - middle(s)) / half
	var at: Vector2 = place.call(s, y)
	var along := (s - start) / length - 0.2 * u * u + WANDER * (sample(at / 520.0 + now * Vector2(0.021, -0.016)) - 0.5)
	var which := floorf(along + 0.5)
	var beat := now * PACE * (1.0 + 0.13 * sin(which * 5.0)) + which * 2.4 + 1.1 * sin(u * 2.0 + which)
	var from := along - which + 0.05 * sin(u * 3.1 + which * 2.3) - 0.07 * cos(beat)
	return Vector3(pow(maxf(0.0, 1.0 - 2.0 * absf(from)), 1.35) * (0.84 + 0.26 * sin(beat)), from, smoothstep(-0.5, 0.8, sin(beat - 0.8)))


# El mismo ruido que leen los shaders.
static func sample(at: Vector2) -> float:
	var x := at.x * NOISE_SIZE - 0.5
	var y := at.y * NOISE_SIZE - 0.5
	var i := floori(x)
	var j := floori(y)
	var top := lerpf(grain(i, j), grain(i + 1, j), x - i)
	return lerpf(top, lerpf(grain(i, j + 1), grain(i + 1, j + 1), x - i), y - j)


static func grain(i: int, j: int) -> float:
	return noise[posmod(j, NOISE_SIZE) * NOISE_SIZE + posmod(i, NOISE_SIZE)] / 255.0


func height(s: float, y: float) -> float:
	var most := strength(s, y)
	return tall * most * (form(s, y).x - TROUGH) if most > 0.0 else 0.0


# Cuánta espuma rota hay en un punto: frena al kayak. La misma cuenta está en `cover`, en
# `river_wave_foam.gdshader`: frena la que se ve.
func foam(s: float, y: float) -> float:
	var most := strength(s, y)
	if most <= 0.0:
		return 0.0
	var here := form(s, y)
	var down := lerpf(0.10, 0.36, here.z)
	return (here.z * smoothstep(-down, -down * 0.25, here.y) * (1.0 - smoothstep(0.015, 0.09, here.y))
		* smoothstep(0.075, 0.2, tall * most / length))


# Las olas y sus olitas, en una malla fina, y la espuma, en capas apiladas. La altura la
# ponen los shaders en cada cuadro. Las caras van de la más lejana a la más cercana: cada
# ola tapa lo que tiene detrás.
static func build(view, field, trains: Array, ratio: float, pack: Callable) -> Array:
	var water := []
	var froth := []
	for train in trains:
		water.append_array(train.grid(view, field, ratio, pack, -0.7, train.count + 1.0, WIDE, GRID))
		froth.append_array(train.grid(view, field, ratio, pack, 0.0, train.count, 1.0, FOAM_GRID))
	return [to_mesh(water, 0), to_mesh(froth, LAYERS), build_drops(view, trains)]


# Cuadraditos entre dos lugares de la tanda y hasta cierto ancho.
func grid(view, field, ratio: float, pack: Callable, from: float, to: float, wide: float, cell_size: float) -> Array:
	var rows := ceili((to - from) * length / cell_size) + 1
	var lanes := ceili(half * wide * 2.0 / cell_size) + 1
	var spots := []
	var cells := []
	for i in rows:
		var s := start + length * lerpf(from, to, i / float(rows - 1))
		for j in lanes:
			var y := middle(s) + half * wide * (j / float(lanes - 1) * 2.0 - 1.0)
			var p: Vector2 = view.river_point(s, y)
			var flow: Vector2 = pack.call(field.velocity(view, s, y) / ratio)
			spots.append([view.iso(p, -view.slope.wave(s, y)), p, flow, strength(s, y), around(view, s, y),
				Vector4((s - start) / length, (y - middle(s)) / half, tall, length),
				Vector4((view.river_point(s + 1.0, y) - p).angle(), half, (strength(s + 3.0, y) - strength(s - 3.0, y)) / 6.0, (strength(s, y + 3.0) - strength(s, y - 3.0)) / 6.0)])
			if i > 0 and j > 0:
				var k := spots.size() - 1
				var cell := [spots[k - lanes - 1], spots[k - lanes], spots[k], spots[k - 1]]
				if cell.any(func(spot): return spot[3] > 0.0 or (wide > 1.0 and spot[4] > 0.0)):
					var steep := 0.0 # La mayor espuma que puede haber en el cuadradito.
					for spot: Array in cell:
						steep = maxf(steep, THICK * smoothstep(0.075, 0.2, tall * minf(1.0, spot[3] + 0.01) / length))
					cells.append([p.x + p.y, cell, steep])
	return cells


static func to_mesh(cells: Array, layers: int) -> ArrayMesh:
	if cells.is_empty():
		return null
	cells.sort_custom(func(a, b): return a[0] < b[0])
	var points := PackedVector2Array()
	var ground := PackedVector2Array()
	var colors := PackedColorArray()
	var shape := PackedFloat32Array() # Lugar en la tanda, a lo largo y a lo ancho, alto y largo de ola.
	var lay := PackedFloat32Array() # Rumbo río abajo, medio ancho y cuánto cambia la fuerza hacia cada lado.
	var indices := PackedInt32Array()
	for layer in maxi(1, layers):
		var known := {}
		var height := THICK * PILE * layer / maxi(1, layers)
		for cell: Array in cells:
			# Hasta acá no llega ni el bulto más alto: no se dibuja.
			if layers and height > cell[2] * 1.35 + 2.5 * sqrt(cell[2]) + 7.2:
				continue
			var corners := []
			for spot: Array in cell[1]:
				var key: Vector2 = spot[1]
				if not known.has(key):
					known[key] = points.size()
					points.append(spot[0])
					ground.append(spot[1])
					colors.append(Color(spot[2].x, spot[2].y, spot[3], layer / float(layers) if layers else spot[4]))
					var a: Vector4 = spot[5]
					var b: Vector4 = spot[6]
					shape.append_array(PackedFloat32Array([a.x, a.y, a.z, a.w]))
					lay.append_array(PackedFloat32Array([b.x, b.y, b.z, b.w]))
				corners.append(known[key])
			for k: int in [0, 1, 2, 0, 2, 3]:
				indices.append(corners[k])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = ground
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_CUSTOM0] = shape
	arrays[Mesh.ARRAY_CUSTOM1] = lay
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {},
		(Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT))
	return mesh


# Las gotas que saltan del filo cuando la ola rompe. Cada una es un cuadradito; el vuelo
# lo hace `river_wave_drops.gdshader`.
static func build_drops(view, trains: Array) -> ArrayMesh:
	var points := PackedVector2Array()
	var ground := PackedVector2Array()
	var colors := PackedColorArray() # Esquina, fuerza de la ola y tamaño.
	var shape := PackedFloat32Array() # Qué ola, a lo ancho, alto y largo.
	var luck := PackedFloat32Array() # Rumbo y tres azares.
	var indices := PackedInt32Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for train in trains:
		for which in range(1, train.count):
			for k in DROPS:
				var u := rng.randf_range(-0.7, 0.7)
				var s: float = train.start + (which + 0.2 * u * u) * train.length
				var y: float = train.middle(s) + u * train.half
				var p: Vector2 = view.river_point(s, y)
				var at: Vector2 = view.iso(p, -view.slope.wave(s, y))
				var heading: float = (view.river_point(s + 1.0, y) - p).angle()
				var chance := [rng.randf(), rng.randf(), rng.randf()]
				var size := rng.randf()
				var first := points.size()
				for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
					points.append(at)
					ground.append(p)
					colors.append(Color(corner.x, corner.y, train.strength(s, y), size))
					shape.append_array(PackedFloat32Array([which, u, train.tall, train.length]))
					luck.append_array(PackedFloat32Array([heading, chance[0], chance[1], chance[2]]))
				for corner: int in [0, 1, 2, 0, 2, 3]:
					indices.append(first + corner)
	if points.is_empty():
		return null
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = ground
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_CUSTOM0] = shape
	arrays[Mesh.ARRAY_CUSTOM1] = luck
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {},
		(Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT))
	return mesh
