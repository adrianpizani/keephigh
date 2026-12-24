@tool
extends RefCounted

const MID_START := 0.52 # Fracción de orilla a borde del canal profundo.
const DEPTH := [0.0, 7.0, 19.0, 36.0]
# Agua cristalina: un tono por profundidad. Cuanto más turbia, más se acercan
# todos a MURK, y las paredes del lecho se confunden con el resto.
const TINT := [Color("#98d7bf"), Color("#6eb5a7"), Color("#46898d"), Color("#2a6171")]
const MURK := Color("#46898d")
const WALL_SHADE := 0.17
# Ni en el agua más clara el fondo compite con lo que pasa en la superficie.
const CLEAREST := 0.4


static func centerline(view, s: float) -> Vector2:
	var lap := floori(s / view.REACH_LENGTH)
	return view.river_point(fposmod(s, view.REACH_LENGTH), 0) + lap * view.river_point(view.REACH_LENGTH, 0)


# Límites laterales del núcleo profundo. La variación de rumbo se mide sobre
# un tramo, algo aguas arriba: el lecho no dobla apenas empieza la curva.
static func deep_band(view, s: float, left: float, right: float) -> Vector2:
	var pivot := centerline(view, s - 65)
	var incoming := pivot - centerline(view, s - 225)
	var outgoing := centerline(view, s + 95) - pivot
	var turn := tanh(incoming.angle_to(outgoing) * 4.5)
	var width := right - left
	var axis := lerpf(left, right, 0.5 - 0.39 * turn)
	var half_width := width * lerpf(0.13, 0.045, absf(turn))
	return Vector2(axis - half_width, axis + half_width)


static func depth_at(view, s: float, y: float) -> float:
	var left: float = view.bank_y_at(s, view.FAR_EDGE)
	var right: float = view.bank_y_at(s, view.NEAR_EDGE)
	return section_depth(y, left, right, deep_band(view, s, left, right))


static func section_depth(y: float, left: float, right: float, band: Vector2) -> float:
	if y <= left or y >= right:
		return DEPTH[0]
	if y >= band.x and y <= band.y:
		return DEPTH[3]
	if y >= lerpf(left, band.x, MID_START) and y <= lerpf(right, band.y, MID_START):
		return DEPTH[2]
	return DEPTH[1]


static func tone(level: int, clarity: float) -> Color:
	return MURK.lerp(TINT[level], clarity * CLEAREST)


# Terrazas y paredes vistas a través del agua. La transparencia decide cuánto se
# notan; nunca deben competir con las marcas de la superficie.
static func build(view, clarity: float) -> ArrayMesh:
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	# Incluir los quiebres exactos de ambas márgenes, en particular la bahía.
	var samples := {0.0: true, float(view.REACH_LENGTH): true}
	for s in range(0, ceili(view.REACH_LENGTH), 12):
		samples[float(s)] = true
	for edge: Array in [view.FAR_EDGE, view.NEAR_EDGE]:
		for p: Vector2 in edge:
			samples[p.x] = true
	var sections := samples.keys()
	sections.sort()
	var rows := []
	for s: float in sections:
		var left: float = view.bank_y_at(s, view.FAR_EDGE)
		var right: float = view.bank_y_at(s, view.NEAR_EDGE)
		var band := deep_band(view, s, left, right)
		var row := PackedVector2Array()
		for y: float in [left, lerpf(left, band.x, MID_START), band.x, band.y, lerpf(right, band.y, MID_START), right]:
			row.append(view.iso(view.river_point(s, y), 0))
		rows.append(row)
	# Cada franja va de un quiebre al siguiente; las de ancho nulo son paredes.
	const LEVELS := [0,1, 1,1, 1,2, 2,2, 2,3, 3,3, 3,2, 2,2, 2,1, 1,1, 1,0]
	# De lo más hondo a lo más alto: piso profundo, su pared, piso intermedio...
	# Visto desde arriba, lo hondo nunca tapa a lo alto, vaya el río hacia donde
	# vaya. Con otro orden los escalones salen dentados donde el río sube.
	for strip: int in [5, 4, 6, 3, 7, 2, 8, 1, 9, 0, 10]:
		var from: int = LEVELS[strip * 2]
		var to: int = LEVELS[strip * 2 + 1]
		var tint := tone(maxi(from, to), clarity)
		if from != to:
			tint = tint.darkened(WALL_SHADE * clarity * CLEAREST)
		var drop_from: Vector2 = Vector2.DOWN * DEPTH[from]
		var drop_to: Vector2 = Vector2.DOWN * DEPTH[to]
		for k in range(1, rows.size()):
			var a: Vector2 = rows[k - 1][strip / 2] + drop_from
			var b: Vector2 = rows[k - 1][(strip + 1) / 2] + drop_to
			var c: Vector2 = rows[k][(strip + 1) / 2] + drop_to
			var d: Vector2 = rows[k][strip / 2] + drop_from
			points.append_array(PackedVector2Array([a, b, c, a, c, d]))
			for corner in 6:
				colors.append(tint)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
