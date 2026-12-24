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
	var width := func(height: float) -> float:
		return dome(height, top, bed, fullness) / dome(0.0, top, bed, fullness)
	var lean := Vector2.from_angle(rng.randf_range(-PI, PI)) * rng.randf_range(0.0, 0.22)
	var tilt := rng.randf_range(-PI, PI)
	var lobe := Vector2(rng.randf_range(-PI, PI), rng.randf_range(-PI, PI))
	for corner in ring:
		var p := corner.rotated(rock.turn)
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
			line.append([p * upper + lean * above, above])
			line.append([p, 0.0])
			line.append([p * lower - lean * below, -below])
			var foot := maxf(bed * rng.randf_range(0.95, 1.15), below + 2.0)
			line.append([p * maxf(lower, width.call(-bed) * rng.randf_range(0.95, 1.2)) - lean * foot, -foot])
		line.append([line[-1][0] * 1.02, -BURIED])
		edges.append(line)
	surface_ring = 4 if rock.rounded else 2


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
	var high := ring - 1 if ring == surface_ring else ring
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
		flat.append(view.iso(line[surface_ring][0], 0))
	return signf(area(flat))


# Lo que sobresale del agua.
func build_body(view) -> ArrayMesh:
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	var front := facing(view)
	for ring in range(surface_ring - 1, -1, -1):
		for i in edges.size():
			var next := (i + 1) % edges.size()
			var quad := PackedVector2Array()
			for spot: Array in [edges[i][ring + 1], edges[next][ring + 1], edges[next][ring], edges[i][ring]]:
				quad.append(view.iso(spot[0], spot[1]))
			if area(quad) * front > 0.0:
				add_quad(points, colors, quad, facet(i, ring))
	for i in range(1, edges.size() - 1):
		for k: int in [0, i, i + 1]:
			points.append(view.iso(edges[k][0][0], edges[k][0][1]))
			colors.append(stone(1.0))
	return to_mesh(points, colors)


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
