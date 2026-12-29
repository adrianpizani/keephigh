@tool
extends RefCounted

# El slide: agua lisa que se monta sobre una roca redonda, de punta o en diagonal. No
# rompe, así que no hace espuma. Nace en el vértice que mira a la corriente, donde es más
# alta y gruesa, y corre hacia los dos lados hasta los hombros; ahí empieza la espuma
# (`add_tail`, en `river_foam.gd`). Sigue el volumen de la roca: en una alta moja el pie;
# en una baja tapa el vértice y pasa por arriba. Por ahora es sólo dibujo.
const HEIGHT := 12.0 # Cuánto trepa en el vértice: 25 son un metro.
const THICK := 7.0 # Espesor del agua contra la cara.
const SPREAD := 17.0 # Desde dónde empieza a levantarse el agua, delante de la roca.
const LONGEST := 80.0 # Cada lado, desde el vértice.
const WIDTH := 30.0 # La roca más angosta que lo tiene.
const ROOM := 24.0 # Lejos de la orilla: por ahí se rema.
const STEP := 4.0
const ROWS := 9 # Del agua al filo; después va la franja mojada de roca.
const TO_LIGHT := Vector2(0.267, -0.964) # La misma luz que en `river_rock_solid.gd`.


# Qué rocas lo tienen y con qué fuerza.
static func choose(view, field) -> void:
	for rock in field.rocks:
		rock.slick = 0.0
		if rock.blunt > 0.5 or rock.shoulders.y - rock.shoulders.x < WIDTH:
			continue
		var tip := Vector2(INF, 0.0)
		for p: Vector2 in rock.outline:
			if p.x < tip.x:
				tip = p
		var at: Vector2 = view.river_beside(rock.at, (tip + Vector2(-8.0, 0.0)).rotated(rock.turn))
		if minf(at.y - view.bank_y_at(at.x, view.FAR_EDGE), view.bank_y_at(at.x, view.NEAR_EDGE) - at.y) < ROOM:
			continue
		field.velocity(view, at.x, at.y)
		var cover: float = field.bay_cover(at)
		for other in field.rocks_near(at.x):
			if other != rock:
				cover = maxf(cover, other.shelter(at))
		var strong: float = smoothstep(0.5, 0.85, field.rush) * (1.0 - cover)
		if strong > 0.3:
			rock.slick = strong


# Devuelve la malla de lo que queda detrás de las rocas; lo que va por delante de cada
# una queda en `rock.sheet`.
static func build(view, field) -> ArrayMesh:
	var behind := Film.new()
	for rock in field.rocks:
		rock.sheet = null
		if rock.slick > 0.0:
			var ahead := Film.new()
			var stone = rock.lead() # En un montón, la piedra que parte el agua.
			stone.slick = rock.slick
			cover_rock(view, stone, behind, ahead, rock.under_another.bind(stone)) # Hasta donde empieza otra.
			rock.sheet = ahead.to_mesh()
	return behind.to_mesh()


static func cover_rock(view, rock, behind: Film, ahead: Film, taken: Callable) -> void:
	var solid = rock.solid_in(view)
	var ring: int = solid.surface_ring
	var count: int = solid.edges.size()
	var onward := Vector2.from_angle(rock.turn)
	# El vértice: lo que está más río arriba del contorno.
	var tip := 0
	var rim := PackedVector2Array()
	for i in count:
		rim.append(solid.edges[i][ring][0])
		if rim[i].dot(onward) < rim[tip].dot(onward):
			tip = i
	# Hasta dónde llega cada lado: el punto más ancho, sin pasarse de largo.
	var stops := [] # Lugar en el contorno (esquina y fracción) y distancia con signo.
	for way: int in [-1, 1]:
		var line := []
		var gone := 0.0
		var i := tip
		var side := signf((rim[posmod(tip + way, count)] - rim[tip]).dot(onward.orthogonal()))
		while gone < LONGEST and line.size() < 60:
			var next := posmod(i + way, count)
			var edge := rim[i].distance_to(rim[next])
			if side * (rim[next] - rim[i]).dot(onward.orthogonal()) <= 0.05 * edge:
				break
			var pieces := maxi(1, ceili(edge / STEP))
			var hidden := false
			for k in range(1, pieces + 1):
				var t := k / float(pieces)
				hidden = taken.call(rim[i].lerp(rim[next], t))
				if hidden:
					break
				line.append([mini(i, next) if absi(i - next) == 1 else count - 1, t if (i < next) == (absi(i - next) == 1) else 1.0 - t, way * (gone + edge * t)])
			if hidden:
				break
			gone += edge
			i = next
		if line.is_empty():
			return
		var whole: float = minf(LONGEST, absf(line[-1][2]))
		line = line.filter(func(stop): return absf(stop[2]) <= whole + 0.01)
		for stop: Array in line:
			stop.append(absf(stop[2]) / whole)
		if way < 0:
			line.reverse()
			stops.append_array(line)
			stops.append([tip, 0.0, 0.0, 0.0])
		else:
			stops.append_array(line)
	var base: Vector2 = view.iso(view.river_point(rock.at.x, rock.at.y), 0)
	var most: float = HEIGHT * rock.slick * clampf(rock.radius / 32.0, 0.7, 1.25)
	var spots := []
	for stop: Array in stops:
		var far: float = stop[3]
		var tall := most * (1.0 - pow(far, 1.7))
		var a: int = stop[0]
		var b := (a + 1) % count
		var out := outward(rim, a, b, stop[1], count)
		for row in ROWS + 1:
			var v := row / float(ROWS - 1)
			var high := tall * (1.0 - pow(1.0 - minf(v, 1.0), 1.7)) + (3.0 if row == ROWS else 0.0) # Lomo redondo.
			var loose := pow(1.0 - minf(v, 1.0), 1.0)
			var from := on_rock(solid, a, b, stop[1], high)
			var spot: Vector2 = from[0] + out * ((THICK * (1.0 - pow(1.0 - loose, 3.0)) + SPREAD * pow(loose, 2.2)) * lerpf(1.0, 0.35, far))
			var world: Vector2 = view.river_point(rock.at.x, rock.at.y) + spot
			# Al pie manda el agua que tiene adelante, que en un escalón está más alta.
			var level: Vector2 = view.iso(world, 0) - base - view.flat(spot, 0)
			spots.append([base + view.flat(spot, from[1]) + level * loose, Vector3(spot.x, spot.y, from[1]), world, stop[2], v, far, tall])
	var front: float = solid.facing(view)
	var wide := ROWS + 1
	# El agua no dobla en ángulo: rodea las aristas en curva, más cuanto más lejos de la
	# piedra.
	for pass_by in 6:
		var last := spots.map(func(spot): return [spot[0], spot[1]])
		for j in range(1, stops.size() - 1):
			for i in ROWS:
				var ease := 0.5 * sqrt(1.0 - i / float(ROWS - 1))
				var here := j * wide + i
				for part in 2:
					spots[here][part] = last[here][part] * (1.0 - ease) + (last[here - wide][part] + last[here + wide][part]) * 0.5 * ease
	# Cuánto mira cada punto hacia la luz, sin quiebres: es agua, no piedra.
	for j in stops.size():
		for i in wide:
			var along: Vector3 = spots[mini(j + 1, stops.size() - 1) * wide + i][1] - spots[maxi(j - 1, 0) * wide + i][1]
			var up: Vector3 = spots[j * wide + mini(i + 1, wide - 1)][1] - spots[j * wide + maxi(i - 1, 0)][1]
			var normal := along.cross(up).normalized()
			if normal.dot(Vector3(spots[j * wide + i][1].x, spots[j * wide + i][1].y, 20.0)) < 0.0:
				normal = -normal
			spots[j * wide + i].append(clampf(0.5 + 0.5 * Vector2(normal.x, normal.y).dot(TO_LIGHT) + 0.25 * normal.z, 0.0, 1.0))
	for j in range(1, stops.size()):
		for i in range(1, wide):
			var cell := [spots[(j - 1) * wide + i - 1], spots[j * wide + i - 1], spots[j * wide + i], spots[(j - 1) * wide + i]]
			var quad := PackedVector2Array(cell.map(func(spot): return spot[0]))
			var seen: float = rock.Solid.area(quad) * front
			if i == wide - 1 and seen <= 0.0:
				continue # La roca mojada del otro lado no se ve.
			(ahead if seen > 0.0 else behind).add(cell)


# Hacia dónde mira el contorno; en las esquinas gira de a poco.
static func outward(rim: PackedVector2Array, a: int, b: int, t: float, count: int) -> Vector2:
	var mean := func(corner: int) -> Vector2:
		var n := (rim[(corner + 1) % count] - rim[posmod(corner - 1, count)]).orthogonal().normalized()
		return n if n.dot(rim[corner]) > 0.0 else -n
	return (mean.call(a) as Vector2).lerp(mean.call(b), t).normalized()


# Un punto de la piedra a cierta altura. Si la roca es más baja, sigue por arriba hacia
# adentro: el agua le pasa por encima.
static func on_rock(solid, a: int, b: int, t: float, high: float) -> Array:
	var peak := lerpf(solid.edges[a][0][1], solid.edges[b][0][1], t)
	var spot: Vector2 = solid.section(a, minf(high, solid.edges[a][0][1])).lerp(solid.section(b, minf(high, solid.edges[b][0][1])), t)
	if high <= peak:
		return [spot, high]
	return [spot * maxf(0.25, 1.0 - (high - peak) * 0.12), peak + 1.0]


class Film extends RefCounted:
	var points := PackedVector2Array()
	var ground := PackedVector2Array()
	var shape := PackedFloat32Array() # Distancia al vértice, del agua al filo, qué tan lejos y luz.
	var tall := PackedFloat32Array()

	func add(cell: Array) -> void:
		for k: int in [0, 1, 2, 0, 2, 3]:
			var spot: Array = cell[k]
			points.append(spot[0])
			ground.append(spot[2])
			shape.append_array(PackedFloat32Array([spot[3], spot[4], spot[5], spot[7]]))
			tall.append_array(PackedFloat32Array([spot[6], 0.0, 0.0, 0.0]))

	func to_mesh() -> ArrayMesh:
		if points.is_empty():
			return null
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_TEX_UV] = ground
		arrays[Mesh.ARRAY_CUSTOM0] = shape
		arrays[Mesh.ARRAY_CUSTOM1] = tall
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {},
			(Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT))
		return mesh
