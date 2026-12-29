@tool
extends RefCounted

# La roca es un solo cuerpo, de la cima al lecho, y el agua lo corta. Las caras
# cruzan la superficie sin quebrarse: el contorno a flor de agua (`rock.outline`,
# el que mueven el agua y los choques) es sólo la sección a altura 0.
#
# Cada esquina es una línea que baja: puntos [corrimiento, altura], con el tercero
# siempre a flor de agua.
const COLUMN := 4.0 # Distancia entre bajadas al buscar el fondo.
const DIVE := 1.5 # Paso al buscarlo.
const BURIED := 60.0 # Más abajo que cualquier fondo.
var edges := []
var ground := PackedFloat32Array() # En una roca de costa, a qué altura la corta la tierra; 0 en el agua.
var surface_ring := 2 # Lugar del punto a flor de agua en cada línea.


func _init(view, rock) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(rock.at.x * 7.0) * 1000 + int(rock.at.y * 13.0) # Siempre la misma roca.
	var ring: PackedVector2Array = rock.outline
	if rock.rounded:
		ring = trim_corners(trim_corners(ring))
	var top: float = rock.radius * rng.randf_range(0.42, 0.62)
	var bed: float = maxf(view.Bed.DEPTH[1], view.Bed.depth_at(view, rock.at.x, rock.at.y))
	# Perfil de domo: 2 es un huevo; menos, más cónico; más, de paredes paradas.
	var fullness := rng.randf_range(1.7, 2.7)
	if rock.flush:
		top = 2.0
		fullness = 8.0 # Un bloque: si no, se abriría como una campana bajo el agua.
	var width := func(height: float) -> float:
		return dome(height, top, bed, fullness) / dome(0.0, top, bed, fullness)
	var lean := Vector2.from_angle(rng.randf_range(-PI, PI)) * rng.randf_range(0.0, 0.22)
	var tilt := rng.randf_range(-PI, PI)
	var lobe := Vector2(rng.randf_range(-PI, PI), rng.randf_range(-PI, PI))
	var cut := {} # Esquinas agregadas sobre la orilla.
	var big: bool = rock.radius >= 70.0
	if rock.rooted:
		# Tan grande, cada cara se parte en dos.
		var finer := PackedVector2Array()
		for i in ring.size():
			if not big:
				finer.append(ring[i])
				continue
			finer.append_array([ring[i], ring[i].lerp(ring[(i + 1) % ring.size()], rng.randf_range(0.35, 0.65))])
		var found := shore_cut(view, rock, finer)
		ring = found[0]
		ground = found[1]
		var land := 0.0
		for height in ground:
			land = maxf(land, height)
		if rock.in_wall:
			# Sólo la mitad que asoma; la otra está adentro de la barranca.
			var outside := PackedVector2Array()
			for i in ring.size():
				if ground[i] <= 0.0:
					outside.append(ring[i])
			ring = outside
			ground = PackedFloat32Array()
			lean = Vector2.ZERO
			top = rock.radius * rng.randf_range(0.45, 0.8)
		else:
			top = maxf(top, land + (24.0 if big else rock.radius * rng.randf_range(0.36, 0.6)))
		fullness = 2.6
	for corner in ring:
		if cut.has(corner): # La misma arista, una vez en el agua y otra en tierra.
			edges.append(cut[corner])
			continue
		var p := corner.rotated(rock.turn)
		if rock.rooted and not big:
			var line := shore_block(p, top, bed, rock.rounded, lean * 0.6, tilt, rng)
			edges.append(line)
			cut[corner] = line
			continue
		var angle := p.angle()
		var above := top * (0.24 if rock.rounded else rng.randf_range(0.3, 0.62))
		var below := bed * (0.25 if rock.rounded else rng.randf_range(0.35, 0.85))
		# Misma pendiente a los dos lados de la superficie: una sola cara.
		var slope: float = (width.call(-below) - width.call(above)) / (above + below)
		if not rock.rounded:
			slope *= rng.randf_range(0.75, 1.2)
		var upper := 1.0 - slope * above
		var lower := 1.0 + slope * below
		var line := []
		if rock.rounded:
			var bump := func(height: float) -> float:
				var far := absf(height) / (absf(height) + 6.0)
				return 1.0 + 0.09 * far * (sin(2.0 * angle + lobe.x + height * 0.04) + 0.6 * sin(3.0 * angle + lobe.y))
			for part: float in [0.98, 0.82, 0.52]:
				var height := top * part
				line.append([p * minf(upper, maxf(0.24, width.call(height))) * bump.call(height) + lean * height, height])
			line.append([p * upper * bump.call(above) + lean * above, above])
			line.append([p, 0.0])
			line.append([p * lower * bump.call(-below) - lean * below, -below])
			for part: float in [0.6, 1.0]:
				line.append([p * maxf(lower, width.call(-bed * part)) * bump.call(-bed * part) - lean * bed * part, -bed * part])
		else:
			var peak := top * (1.0 + 0.16 * cos(angle - tilt))
			line.append([p * minf(upper * 0.92, maxf(0.46, width.call(top * 0.9)) * rng.randf_range(0.82, 1.08)) + lean * peak, peak])
			if rock.rooted: # Un escalón más de piedra entre la cima y la cara de abajo.
				var middle := lerpf(above, peak, rng.randf_range(0.4, 0.7))
				line.append([p * lerpf(upper, minf(upper * 0.92, 0.6), 0.45) * rng.randf_range(0.92, 1.08) + lean * middle, middle])
			line.append([p * upper + lean * above, above])
			line.append([p, 0.0])
			line.append([p * lower - lean * below, -below])
			var foot := maxf(bed * rng.randf_range(0.95, 1.15), below + 2.0)
			line.append([p * maxf(lower, width.call(-bed) * rng.randf_range(0.95, 1.2)) - lean * foot, -foot])
		line.append([line[-1][0] * 1.02, -BURIED])
		cut[corner] = line
		edges.append(line)
	surface_ring = 4 if rock.rounded else (3 if rock.rooted else 2)


# Una roca de costa común: un bloque de paredes paradas, alto para su ancho porque
# tiene que pasar la barranca. Cada franja es más angosta que la de abajo.
static func shore_block(p: Vector2, top: float, bed: float, smooth: bool, lean: Vector2, tilt: float, rng: RandomNumberGenerator) -> Array:
	var line := []
	var tiers := [[0.98, 0.4], [0.84, 0.68], [0.6, 0.86], [0.26, 0.97]] if smooth else [[1.0, 0.56], [0.74, 0.79], [0.38, 0.94]]
	for tier: Array in tiers:
		var height: float = top * tier[0]
		var part: float = tier[1]
		if not smooth:
			height *= 1.0 + 0.13 * cos(p.angle() - tilt) + (0.0 if tier[0] == 1.0 else rng.randf_range(-0.1, 0.1))
			part *= rng.randf_range(0.93, 1.05)
		line.append([p * part + lean * height, height])
	line.append([p, 0.0])
	line.append([p * 1.05, -bed * 0.5])
	line.append([p * 1.1, -bed])
	line.append([p * 1.12, -BURIED])
	return line


# Parte el contorno donde cruza la orilla. Cada cruce va dos veces, una con la tierra
# abajo y otra con el agua: ahí la roca sigue la barranca.
static func shore_cut(view, rock, ring: PackedVector2Array) -> Array:
	var edge: Array = view.FAR_EDGE if rock.rooted < 0 else view.NEAR_EDGE
	var inland := func(corner: Vector2) -> float: # Positivo en tierra.
		var spot: Vector2 = view.river_beside(rock.at, corner.rotated(rock.turn))
		return rock.rooted * (spot.y - view.bank_y_at(spot.x, edge))
	var height := func(corner: Vector2) -> float:
		var s: float = view.river_beside(rock.at, corner.rotated(rock.turn)).x
		return view.land_top(s, rock.rooted) - view.slope.level(rock.at.x, rock.at.y)
	var points := PackedVector2Array()
	var heights := PackedFloat32Array()
	for i in ring.size():
		var a := ring[i]
		var b := ring[(i + 1) % ring.size()]
		var from: float = inland.call(a)
		var to: float = inland.call(b)
		points.append(a)
		heights.append(height.call(a) if from > 0.0 else 0.0)
		if (from > 0.0) != (to > 0.0):
			var shore := a.lerp(b, from / (from - to))
			for dry: bool in [from > 0.0, to > 0.0]:
				points.append(shore)
				heights.append(height.call(shore) if dry else 0.0)
	return [points, heights]


static func dome(height: float, top: float, bed: float, fullness: float) -> float:
	var down := clampf((top - height) / (top + bed), 0.0, 1.0)
	return pow(1.0 - pow(1.0 - down, fullness), 1.0 / fullness)


# Dónde está una esquina a cierta altura.
func section(corner: int, height: float) -> Vector2:
	var line: Array = edges[corner]
	for k in range(1, line.size()):
		if height >= line[k][1]:
			return (line[k - 1][0] as Vector2).lerp(line[k][0], clampf(inverse_lerp(line[k - 1][1], line[k][1], height), 0.0, 1.0))
	return line[-1][0]


# Tono de una cara según hacia dónde mira, igual arriba y abajo del agua.
func facet(corner: int, ring: int) -> Color:
	# La franja que cruza la superficie es una sola cara, partida por el agua.
	var high := ring - 1 if ring == surface_ring and ring > 0 else ring
	var low := ring + 1 if ring == surface_ring - 1 else ring
	low = maxi(low, high + 1)
	var next := (corner + 1) % edges.size()
	var a := solid_point(corner, high) + solid_point(corner, low)
	var b := solid_point(next, high) + solid_point(next, low)
	var up := solid_point(corner, high) + solid_point(next, high) - solid_point(corner, low) - solid_point(next, low)
	var normal := (b - a).cross(up).normalized()
	var middle: Vector2 = edges[corner][surface_ring][0] + edges[next][surface_ring][0]
	if normal.x * middle.x + normal.y * middle.y < 0.0:
		normal = -normal
	var side := (1.0 + Vector2(normal.x, normal.y).normalized().dot(Vector2.from_angle(-1.3))) * 0.5
	return stone(lerpf(side * 0.8, 1.0, clampf(normal.z, 0.0, 1.0)))


func solid_point(corner: int, ring: int) -> Vector3:
	var spot: Array = edges[corner][ring]
	return Vector3(spot[0].x, spot[0].y, spot[1])


# Sentido de giro del contorno en pantalla: distingue las caras que se ven.
func facing(view) -> float:
	var flat := PackedVector2Array()
	for line: Array in edges:
		flat.append(view.flat(line[surface_ring][0], 0))
	return signf(area(flat))


# Un punto de la arista, o donde la corta la tierra si queda enterrado.
func foot(corner: int, ring: int) -> Array:
	var spot: Array = edges[corner][ring]
	if ground.is_empty() or spot[1] >= ground[corner]:
		return spot
	return [section(corner, ground[corner]), ground[corner]]


# Lo que sobresale del agua.
func build_body(view, rock) -> ArrayMesh:
	return draw_faces(view, faces(view, rock))


# Varias rocas en un solo cuerpo: de la primera salen las demás. Es lo mismo que hace la
# tierra con una roca de costa: se dibuja sólo lo que asoma, y donde una entra en la otra
# queda una arista.
static func build_pile(view, stones: Array) -> ArrayMesh:
	var trunk = stones[0]
	var planes: Array = trunk.solid_in(view).planes()
	# En qué dirección se aleja uno de la cámara sin moverse en la pantalla.
	var right: Vector2 = view.flat(Vector2.RIGHT, 0)
	var down: Vector2 = view.flat(Vector2.DOWN, 0)
	var toward := Vector2(-down.x, right.x)
	if view.flat(toward, 0).y < 0.0:
		toward = -toward
	var eye := Vector3(toward.x, toward.y, view.flat(toward, 0).y / -view.flat(Vector2.ZERO, 1.0).y)
	var back := []
	var front := []
	for k in range(1, stones.size()):
		var shift := Vector3(stones[k].offset.x, stones[k].offset.y, 0.0)
		for face: Array in stones[k].solid_in(view).faces(view, stones[k]):
			var rest := PackedVector3Array()
			for p: Vector3 in face[0]:
				rest.append(p + shift)
			# Un poco más clara: si dos caras caen en el mismo tono, la unión no se lee.
			var tint: Color = face[1].lightened(0.09)
			# Cada cara de la grande separa un pedazo que está afuera: delante de ella, si
			# esa cara mira a la cámara; detrás, si no. Lo que sobra al final está adentro.
			for plane: Plane in planes:
				var outside := above(rest, plane)
				if outside.size() > 2:
					(front if plane.normal.dot(eye) > 0.0 else back).append([outside, tint])
				rest = above(rest, -plane)
				if rest.size() < 3:
					break
	return draw_faces(view, back + trunk.solid_in(view).faces(view, trunk) + front)


# Los planos de todas sus caras, corridos hasta dejar el cuerpo entero de un lado.
func planes() -> Array:
	var found := []
	var corners := PackedVector3Array()
	for i in edges.size():
		for ring in surface_ring + 2:
			corners.append(solid_point(i, ring))
	var add := func(a: Vector3, b: Vector3, c: Vector3) -> void:
		var normal := (b - a).cross(c - a).normalized()
		if normal.length() < 0.5:
			return
		var far := -INF
		var near := INF
		for corner in corners:
			far = maxf(far, normal.dot(corner))
			near = minf(near, normal.dot(corner))
		# Hacia afuera es el lado donde el cuerpo casi no pasa de la cara.
		var here := normal.dot(a)
		found.append(Plane(normal, far) if far - here < here - near else Plane(-normal, -near))
	add.call(solid_point(0, 0), solid_point(edges.size() / 3, 0), solid_point(edges.size() * 2 / 3, 0))
	for ring in surface_ring:
		for i in edges.size():
			add.call(solid_point(i, ring + 1), solid_point((i + 1) % edges.size(), ring + 1), solid_point(i, ring))
	return found


# La parte de una cara que queda del lado de afuera de un plano.
static func above(face: PackedVector3Array, plane: Plane) -> PackedVector3Array:
	var over := PackedFloat32Array()
	for p in face:
		over.append(plane.distance_to(p))
	return keep_above(face, over)


# Las caras que mira la cámara, de abajo hacia arriba: esquinas (corrimiento y altura) y tono.
func faces(view, rock) -> Array:
	var found := []
	var front := facing(view)
	# Lo que queda del lado del agua, detrás de la barranca, no se ve.
	var sight: float = view.bank_sight(rock.at.x, rock.rooted) if rock.rooted and not rock.in_wall else 0.0
	var inland := Vector2.ZERO
	var shore := 0.0
	var land := 0.0
	if sight > 0.0:
		inland = (view.river_point(rock.at.x, rock.rooted) - view.river_point(rock.at.x, 0.0)).normalized()
		shore = rock.rooted * (view.bank_y_at(rock.at.x, view.FAR_EDGE if rock.rooted < 0 else view.NEAR_EDGE) - rock.at.y)
		land = view.land_top(rock.at.x, rock.rooted) - view.slope.level(rock.at.x, rock.at.y)
	for ring in range(surface_ring - 1, -1, -1):
		for i in edges.size():
			var next := (i + 1) % edges.size()
			var quad := PackedVector3Array()
			var flat := PackedVector2Array()
			var over := PackedFloat32Array() # Cuánto pasa por encima de la vista de la tierra.
			for spot: Array in [foot(i, ring + 1), foot(next, ring + 1), foot(next, ring), foot(i, ring)]:
				quad.append(Vector3(spot[0].x, spot[0].y, spot[1]))
				flat.append(view.flat(spot[0], spot[1]))
				if sight > 0.0:
					var away: float = shore - (spot[0] as Vector2).dot(inland)
					over.append(spot[1] + maxf(away, 0.0) * sight - land + 1.0) # Uno de más, para que no quede una rendija.
			if area(flat) * front <= 0.0:
				continue
			if sight > 0.0 and (ground[i] > 0.0) != (ground[next] > 0.0):
				continue # Es la misma arista, en el agua y en tierra.
			if sight > 0.0 and ground[i] <= 0.0 and ground[next] <= 0.0:
				quad = keep_above(quad, over)
			if quad.size() > 2:
				found.append([quad, facet(i, ring)])
	var cap := PackedVector3Array()
	for i in edges.size():
		cap.append(solid_point(i, 0))
	found.append([cap, stone(1.0)])
	return found


static func draw_faces(view, list: Array) -> ArrayMesh:
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	for face: Array in list:
		var corners: PackedVector3Array = face[0]
		for k in range(1, corners.size() - 1):
			for corner: int in [0, k, k + 1]:
				points.append(view.flat(Vector2(corners[corner].x, corners[corner].y), corners[corner].z))
				colors.append(face[1])
	return to_mesh(points, colors)


# La parte de una cara donde `over` es positivo.
static func keep_above(face: PackedVector3Array, over: PackedFloat32Array) -> PackedVector3Array:
	var kept := PackedVector3Array()
	for i in face.size():
		var next := (i + 1) % face.size()
		if over[i] >= 0.0:
			kept.append(face[i])
		if (over[i] >= 0.0) != (over[next] >= 0.0):
			kept.append(face[i].lerp(face[next], over[i] / (over[i] - over[next])))
	return kept


static func add_quad(points: PackedVector2Array, colors: PackedColorArray, quad: PackedVector2Array, tint: Color) -> void:
	for corner: int in [0, 1, 2, 0, 2, 3]:
		points.append(quad[corner])
		colors.append(tint)


static func to_mesh(points: PackedVector2Array, colors: PackedColorArray) -> ArrayMesh:
	if points.is_empty():
		return null
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


# Pocos tonos planos, como el resto del dibujo.
static func stone(light: float) -> Color:
	return Color("#485252").lerp(Color("#b3b7a3"), snappedf(clampf(light, 0.0, 1.0), 0.2))


static func area(shape: PackedVector2Array) -> float:
	var total := 0.0
	for i in shape.size():
		total += shape[i].cross(shape[(i + 1) % shape.size()])
	return total


static func trim_corners(shape: PackedVector2Array) -> PackedVector2Array:
	var smooth := PackedVector2Array()
	for i in shape.size():
		var next := shape[(i + 1) % shape.size()]
		smooth.append(shape[i].lerp(next, 0.22))
		smooth.append(shape[i].lerp(next, 0.78))
	return smooth
