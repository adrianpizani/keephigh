@tool
extends RefCounted

const MID_START := 0.52 # Fracción de orilla a borde del canal profundo.
const DEPTH := [0.0, 7.0, 19.0, 36.0]
const TINT := [Color("#739d89"), Color("#598d80"), Color("#377778"), Color("#255c69")]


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


static func build(view) -> ArrayMesh:
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var lines := PackedInt32Array()
	# Incluir los quiebres exactos de ambas márgenes, en particular la bahía.
	var samples := {0.0: true, float(view.REACH_LENGTH): true}
	for s in range(0, ceili(view.REACH_LENGTH), 24):
		samples[float(s)] = true
	for edge: Array in [view.FAR_EDGE, view.NEAR_EDGE]:
		for p: Vector2 in edge:
			samples[p.x] = true
	var sections := samples.keys()
	sections.sort()
	# Duplicar los vértices por cara: colores planos, también en las paredes.
	const ROW := 22
	const HEIGHTS := [0,1, 1,1, 1,2, 2,2, 2,3, 3,3, 3,2, 2,2, 2,1, 1,1, 1,0]
	for s: float in sections:
		var left: float = view.bank_y_at(s, view.FAR_EDGE)
		var right: float = view.bank_y_at(s, view.NEAR_EDGE)
		var band := deep_band(view, s, left, right)
		var lm := lerpf(left, band.x, MID_START)
		var rm := lerpf(right, band.y, MID_START)
		var lateral := [left,left, left,lm, lm,lm, lm,band.x, band.x,band.x,
			band.x,band.y, band.y,band.y, band.y,rm, rm,rm, rm,right, right,right]
		for col in ROW:
			var level: int = HEIGHTS[col]
			var y: float = lateral[col]
			var k := points.size()
			points.append(view.iso(view.river_point(s, y), -DEPTH[level]))
			var other: int = HEIGHTS[col ^ 1]
			var tint: Color = TINT[level] if level == other else TINT[maxi(level, other)].darkened(0.20)
			colors.append(tint)
			if col % 2 == 1 and k >= ROW:
				indices.append_array(PackedInt32Array([k-ROW-1, k-ROW, k, k-ROW-1, k, k-1]))
			if k >= ROW and col in [0, 4, 8, 13, 17, 21]:
				lines.append_array(PackedInt32Array([k-ROW, k]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	colors.fill(Color("#315958"))
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = lines
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, arrays)
	return mesh
