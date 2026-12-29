@tool
extends RefCounted

const MID_START := 0.52 # Fracción de orilla a borde del canal profundo.
# Profundidad de cada terraza. No se dibuja: la usan la corriente y la parte
# hundida de las rocas.
const DEPTH := [0.0, 7.0, 19.0, 36.0]
const WATER := Color("#46898d")
const Slope := preload("res://scenes/river_slope.gd")


static func centerline(view, s: float) -> Vector2:
	var lap := floori(s / view.REACH_LENGTH)
	return view.river_point(fposmod(s, view.REACH_LENGTH), 0) + lap * view.river_point(view.REACH_LENGTH, 0)


# Límites laterales del núcleo profundo. La variación de rumbo se mide sobre
# un tramo, algo aguas arriba: el lecho no dobla apenas empieza la curva.
static func deep_band(view, s: float, left: float, right: float) -> Vector2:
	# Una roca de costa corre el canal hacia el paso que queda.
	var open: Vector2 = view.open_banks(s, left, right)
	left = open.x
	right = open.y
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


# El agua, de un solo tono, de orilla a orilla.
static func build(view) -> ArrayMesh:
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	# Incluir los quiebres exactos de ambas márgenes, en particular la bahía, y
	# los de la altura del agua.
	var samples := {0.0: true, float(view.REACH_LENGTH): true}
	for s in range(0, ceili(view.REACH_LENGTH), 12):
		samples[float(s)] = true
	for edge: Array in [view.FAR_EDGE, view.NEAR_EDGE]:
		for p: Vector2 in edge:
			samples[p.x] = true
	for s: float in view.slope.breaks():
		samples[s] = true
	var sections := samples.keys()
	sections.sort()
	var before := []
	for s: float in sections:
		var row := []
		for edge: Array in [view.FAR_EDGE, view.NEAR_EDGE]:
			row.append(view.iso(view.river_point(s, view.bank_y_at(s, edge)), 0))
		if before:
			Slope.quad(points, colors, [before[0], before[1], row[1], row[0]], WATER)
		before = row
	return Slope.to_mesh(points, colors)
