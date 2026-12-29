@tool
extends RefCounted

const MID_START := 0.52 # Fracción de orilla a borde del canal profundo.
# Profundidad de cada terraza. No se dibuja: la usan la corriente y la parte
# hundida de las rocas.
const DEPTH := [0.0, 7.0, 19.0, 36.0]
const SLOPE := 16.0 # Ancho, a cada lado, de la bajada entre dos terrazas.
const WATER := Color("#46898d")
const Slope := preload("res://scenes/river_slope.gd")


# Límites laterales de lo hondo. En una recta, el medio; en una curva, el pozo que la
# vena cava contra la margen de afuera, más ancho y con la playa del lado de adentro.
static func deep_band(view, s: float, left: float, right: float) -> Vector2:
	# Una roca de costa corre el canal hacia el paso que queda.
	var open: Vector2 = view.open_banks(s, left, right)
	var width := open.y - open.x
	var half := width * lerpf(0.13, 0.17, absf(view.thread.lean(s)))
	var axis := clampf(view.thread.at(s), open.x + width * 0.05 + half, open.y - width * 0.05 - half)
	return Vector2(axis - half, axis + half)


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


# Lo mismo, pero pasando de a poco de una terraza a otra: la corriente no cambia de
# rapidez en un borde.
static func flow_depth(y: float, left: float, right: float, band: Vector2) -> float:
	var shore := left if y < (band.x + band.y) * 0.5 else right
	var brink := band.x if shore == left else band.y
	var ahead := absf(y - shore) # Desde la orilla hacia lo hondo.
	var middle := absf(brink - shore) * MID_START
	var ease := minf(SLOPE, middle * 0.5)
	return (DEPTH[1] + (DEPTH[2] - DEPTH[1]) * smoothstep(middle - ease, middle + ease, ahead)
		+ (DEPTH[3] - DEPTH[2]) * smoothstep(-ease, ease, ahead - absf(brink - shore)))


# El agua, de un solo tono, de orilla a orilla.
static func build(view) -> ArrayMesh:
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	# Incluir los quiebres exactos de ambas márgenes, en particular la bahía, y
	# los de la altura del agua.
	var samples := {0.0: true, float(view.reach_length): true}
	for s in range(0, ceili(view.reach_length), 12):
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
