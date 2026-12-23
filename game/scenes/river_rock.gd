@tool
extends RefCounted

# Posición en el río (distancia, margen) y radio a nivel del agua.
var at: Vector2
var radius: float
var pointed: bool
var flanked := false
var coast_side := 1.0
var coast_at: Callable
var coast_gap := 0.0
# Dato del mapa: 0 sólo crea estela; ±1 indica por dónde pasa la vena.
var bypass_side: int


func _init(location: Vector2, size: float, cone := false, bypass := 0) -> void:
	at = location
	radius = size
	pointed = cone
	bypass_side = signi(bypass)


func rim_point(i: int) -> Vector2:
	return at + Vector2.from_angle((2 * i - 1) * PI / 7.0) * radius


func follow_coast(side: float, bank: Callable) -> void:
	coast_side = side
	coast_at = bank
	var corner := rim_point(1 if side > 0 else 0)
	coast_gap = corner.y - float(bank.call(corner.x))


func wake_point(t: float, side: float) -> Vector2:
	# Los vértices 0 y 1 son las esquinas de la cara aguas abajo.
	var corner := rim_point(1)
	var width := lerpf(corner.y - at.y, 0.0 if flanked else radius * 1.1, t)
	var x := corner.x + radius * 5.5 * t
	if bypass_side != 0:
		# Roca de canal: la estela nace detrás del bloque, no en la costa.
		return Vector2(x, at.y + side * width)
	var shore_edge := float(coast_at.call(x)) + coast_gap
	return Vector2(x, shore_edge + (side - coast_side) * width)


func progress(x: float) -> float:
	return (x - rim_point(1).x) / (radius * 5.5)


func shelter(p: Vector2) -> float:
	var t := progress(p.x)
	if t < 0 or t >= 1:
		return 0
	var center := wake_point(t, 0).y
	var width := maxf(0.001, wake_point(t, 1).y - center)
	return (1.0 - smoothstep(0.6, 1, absf(p.y - center) / width)) * (1.0 - smoothstep(0.78, 1, t))


func eddyline_strength(t: float) -> float:
	return lerpf(0.05, 0.78, smoothstep(0, 1, t))


# Sólo se pierde avance hacia adentro al atravesar la línea; no se frena
# el movimiento paralelo al borde, el retorno interior ni la salida.
func entry_drag(start: Vector2, finish: Vector2) -> float:
	var t := progress(start.x)
	var end_t := progress(finish.x)
	if minf(t, end_t) >= 1 or maxf(t, end_t) < 0:
		return 0
	var side := signf(start.y - wake_point(t, 0).y)
	var outside := side * (start.y - wake_point(t, side).y)
	var next := side * (finish.y - wake_point(end_t, side).y)
	var band := clampf(radius * 0.28, 2, 9)
	var crossed := clampf(outside, -band, band) - clampf(next, -band, band)
	return side * maxf(0, crossed) * eddyline_strength(t)


# Aproximar el casco con una cápsula alineada con la proa, no con la pantalla.
func separation(center: Vector2, boat: Vector2, heading: float) -> Vector2:
	var axis := Vector2.from_angle(heading)
	var nearest := boat + axis * clampf((center - boat).dot(axis), -24, 26)
	var delta := nearest - center
	var depth := radius + 11.0 - delta.length()
	if depth <= 0:
		return Vector2.ZERO
	if delta.length_squared() <= 0.0001:
		# Si la roca está sobre el eje, expulsar el extremo completo de la cápsula.
		var along := (center - boat).dot(axis)
		return -axis * (26 - along + depth) if along >= 0 else axis * (24 + along + depth)
	return delta.normalized() * depth


func draw_water(view, origin: Vector2, time: float) -> void:
	var outline := PackedVector2Array()
	for side in [-1, 1]:
		for i in 9:
			if flanked and side == 1 and i == 0:
				continue # Una sola punta.
			var t := i / 8.0 if side == -1 else 1.0 - i / 8.0
			var p := wake_point(t, side)
			outline.append(origin + view.river_point(p.x, p.y))
	view.surface(outline, 0, Color(0.48, 0.77, 0.70, 0.18))
	for side in [-1, 1]:
		for i in 12:
			var t := i / 12.0
			var strength := eddyline_strength(t)
			var a := wake_point(t, side)
			var b := wake_point(t + 0.055, side)
			var shimmer := 0.75 + 0.25 * sin(time / 4.0 + i + side)
			view.draw_line(view.iso(origin + view.river_point(a.x, a.y), 0),
				view.iso(origin + view.river_point(b.x, b.y), 0),
				Color(0.79, 0.93, 0.88, (0.12 + strength) * shimmer), 0.8 + strength * 2, true)
	for i in 4:
		var phase := fposmod(i * 0.25 - time / (radius * 3.0), 1.0)
		var t := 0.12 + phase * 0.55
		var side := 0.33 if i % 2 == 0 else -0.33
		var a := wake_point(t, side)
		var b := wake_point(t + 0.07, side)
		view.draw_line(view.iso(origin + view.river_point(a.x, a.y), 0),
			view.iso(origin + view.river_point(b.x, b.y), 0),
			Color(0.8, 0.94, 0.91, 0.65 * sin(PI * phase)), 2, true)


func draw_submerged(view, origin: Vector2) -> void:
	# Continuación de la cara visible, no una sombra duplicada del bloque.
	# Cada extremo llega sólo hasta su fondo local (también junto a la costa).
	for i in 7:
		var a := rim_point(i)
		var b := rim_point((i + 1) % 7)
		var top_a: Vector2 = view.iso(origin + view.river_point(a.x, a.y), 0)
		var top_b: Vector2 = view.iso(origin + view.river_point(b.x, b.y), 0)
		if top_b.x >= top_a.x - 0.001:
			continue
		var da: float = view.Bed.depth_at(view, a.x, a.y)
		var db: float = view.Bed.depth_at(view, b.x, b.y)
		if maxf(da, db) <= 0.01:
			continue
		var tint := Color("#304f52")
		var contour := PackedVector2Array([top_a, top_b])
		var colors := PackedColorArray([Color(tint, 0.47), Color(tint, 0.47)])
		if db > 0.01:
			contour.append(top_b + Vector2.DOWN * db)
			colors.append(Color(tint, lerpf(0.35, 0.0, db / view.Bed.DEPTH[-1])))
		if da > 0.01:
			contour.append(top_a + Vector2.DOWN * da)
			colors.append(Color(tint, lerpf(0.35, 0.0, da / view.Bed.DEPTH[-1])))
		view.draw_polygon(contour, colors)


func draw_body(view, origin: Vector2) -> void:
	# Dos anillos: base a nivel del agua y meseta horizontal, también en las piedritas.
	var rim := PackedVector2Array()
	var top := PackedVector2Array()
	var turn := -PI / 7.0
	var center: Vector2 = origin + view.river_point(at.x, at.y)
	var peak: Vector2 = view.iso(center, radius * 0.90)
	for i in 7:
		var p := rim_point(i)
		var offset: Vector2 = origin + view.river_point(p.x, p.y) - center
		rim.append(view.iso(origin + view.river_point(p.x, p.y), 0))
		top.append(view.iso(center + offset * 0.68 + Vector2(-0.08, 0.04) * radius, radius * 0.48))
	# Pintar las caras posteriores antes de las que miran a la cámara.
	var faces := [0, 1, 2, 3, 4, 5, 6]
	faces.sort_custom(func(a, b): return rim[a].y + rim[(a + 1) % 7].y < rim[b].y + rim[(b + 1) % 7].y)
	for i: int in faces:
		var j := (i + 1) % 7
		var shade := (1.0 + cos(turn + TAU * (i + 0.5) / 7.0 + 1.3)) * 0.5
		var face := PackedVector2Array([rim[i], rim[j], peak]) if pointed else PackedVector2Array([rim[i], rim[j], top[j], top[i]])
		view.draw_colored_polygon(face, Color("#485252").lerp(Color("#a5aa97"), shade))
	if not pointed:
		view.draw_colored_polygon(top, Color("#b3b7a3"))
