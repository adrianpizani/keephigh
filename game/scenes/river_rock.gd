@tool
extends RefCounted

# Posición en el río (distancia, margen) y radio a nivel del agua.
var at: Vector2
var radius: float
var rounded: bool # Canto rodado; si no, facetada.
const Solid := preload("res://scenes/river_rock_solid.gd")
var solid: Solid
# Tapada: el agua le pasa por encima y detrás deja un hueco (`river_hole.gd`). No se choca ni deja reparo.
var flush := false
var cover := 0.0 # Cuánta agua tiene encima.
# Roca de costa: mitad en tierra y mitad en el agua, y angosta el cauce. -1, sale de
# la margen izquierda; 1, de la derecha; 0, no es de costa. Sólo las que toman buena
# parte del ancho angostan el cauce (`HEADLANDS`, en `river_view.gd`).
var rooted := 0
var in_wall := false # Más baja que su barranca: no asoma arriba, sale de la pared.
var perched := 0.0 # Apoyada en tierra: a qué altura. Es sólo dibujo.
var fixed := false # El mapa dice dónde va: no se corre.
# Lo que cae el escalón que tiene encima; 0 si no toca ninguno.
var ledge := 0.0
const JET := 0.12 # Cuánto acelera el agua a sus costados, por unidad de caída.
var body: ArrayMesh
var flanked := false
var coast_side := 1.0
var coast_at: Callable
var coast_gap := 0.0
# Dato del mapa: 0 sólo crea estela; ±1 indica por dónde pasa la vena.
var bypass_side: int
# Contorno a nivel del agua, alrededor de `at`. Hoy es un heptágono; un modelo
# más realista sólo tiene que traer el suyo y la estela sale de su forma.
var outline := PackedVector2Array()
# Hombros: hasta dónde llega la roca hacia cada margen (x: izquierda, y: derecha)
# y a qué altura del río. Ahí se despega el agua y nacen las eddylines.
var shoulders: Vector2
var shoulder_x: float
# Con contorno propio, los choques usan sus caras; sin él, un círculo.
var shaped := false
var turn := 0.0 # Rumbo del cauce donde está la roca.
var pillow := 0.0 # Cuánta almohada con volumen lleva; la decide `river_foam.gd`.
var apron: ArrayMesh # La parte de esa almohada que se pinta sobre la roca.
var slick := 0.0 # Cuánto slide lleva; lo decide `river_slide.gd`.
var sheet: ArrayMesh # La parte del slide que se pinta sobre la roca.
var front := 0.0 # Cuánto ancho le planta de frente a la corriente.
var blunt := 0.0 # Qué parte de su ancho es: 0, de punta o en diagonal; 1, plantada de frente.
var winding := 1.0 # Sentido en que gira el contorno.
# Un montón: una roca grande de la que salen otras más chicas. Es un solo obstáculo macizo:
# entre ellas no pasa agua. La corriente ve el contorno de todas juntas; los choques, las caras
# de cada una, así que las entradas se sienten como se ven.
var stones := [] # Las piedras, cada una con su cuerpo. Vacío, es una roca sola.
var parts: Array[PackedVector2Array] = [] # El contorno de cada una, en los ejes de ésta.
var offset := Vector2.ZERO # Lo que está corrida una piedra del centro de su montón, en el mundo.
var breadth := 0.0 # Largo de su mayor cara aguas arriba.
# Almohada: cuánto rebota la corriente que choca de frente. Slide: cuánto se
# acelera la que resbala por una cara en diagonal. En partes de la que llega.
const PILLOW_BOUNCE := 0.45
# Retención: cuánto le cuesta al agua de la almohada escaparse hacia los lados.
# 0: se abre enseguida; 1: no sale sola, hay que remar.
const PILLOW_HOLD := 0.55
const SLIDE_BOOST := 0.22
# Siluetas a nivel del agua, de tamaño 1; el agua llega desde -x. Convexas y con
# el origen adentro. `diagonal` tira hacia la derecha; se espeja para el otro lado.
const SHAPES := {
	"ancha": [Vector2(-0.45, -0.85), Vector2(-0.5, 0.8), Vector2(0.1, 0.98), Vector2(0.6, 0.5), Vector2(0.65, -0.4), Vector2(0.2, -0.95)],
	"diagonal": [Vector2(-0.95, -0.3), Vector2(0.45, 0.85), Vector2(0.85, 0.45), Vector2(0.5, -0.5), Vector2(-0.6, -0.7)],
	"cuña": [Vector2(-0.98, 0.05), Vector2(-0.1, 0.7), Vector2(0.6, 0.6), Vector2(0.8, -0.1), Vector2(0.4, -0.7), Vector2(-0.15, -0.72)],
	"redonda": [Vector2(0.98, 0.15), Vector2(0.5, 0.74), Vector2(-0.26, 0.82), Vector2(-0.87, 0.43), Vector2(-0.97, -0.22), Vector2(-0.5, -0.74), Vector2(0.34, -0.8), Vector2(0.91, -0.36)],
	"larga": [Vector2(1.0, 0.0), Vector2(0.71, 0.35), Vector2(-0.17, 0.49), Vector2(-0.87, 0.25), Vector2(-0.98, -0.09), Vector2(-0.64, -0.38), Vector2(0.17, -0.49), Vector2(0.82, -0.29)],
}


# Montones, de tamaño 1: silueta de cada piedra, dónde va, tamaño y giro. La primera es
# la grande, clavada en la costa; las demás le salen del cuerpo. `x`, río abajo; `y`,
# desde la orilla hacia el agua.
const PILES := {
	"hombro": [["ancha", Vector2.ZERO, 1.0, 0.0], ["cuña", Vector2(0.62, 0.52), 0.55, 0.5]],
	"escolta": [["cuña", Vector2.ZERO, 1.0, 0.2], ["ancha", Vector2(-0.6, 0.45), 0.46, 0.3], ["diagonal", Vector2(0.78, 0.2), 0.6, 0.0]],
	"trepada": [["ancha", Vector2.ZERO, 1.0, 0.1], ["cuña", Vector2(0.15, 0.78), 0.42, 0.9], ["ancha", Vector2(0.72, 0.25), 0.62, -0.4], ["cuña", Vector2(-0.62, 0.3), 0.4, 0.0]],
}


func _init(location: Vector2, size: float, smooth := false, bypass := 0) -> void:
	at = location
	radius = size
	rounded = smooth
	bypass_side = signi(bypass)
	var shape := PackedVector2Array()
	for i in 7:
		shape.append(Vector2.from_angle((2 * i - 1) * PI / 7.0) * radius)
	set_outline(shape, false)


func take_shape(kind: String, mirrored := false) -> void:
	var shape := PackedVector2Array()
	for p: Vector2 in SHAPES[kind]:
		shape.append(Vector2(p.x, -p.y if mirrored else p.y) * radius)
	set_outline(shape)


# Arma un montón clavado en una margen. Va después de saber hacia dónde corre el agua
# ahí (`turn`).
func pile_up(view, kind: String, side: int, mirrored := false) -> void:
	var size := radius
	var edge: Array = view.FAR_EDGE if side < 0 else view.NEAR_EDGE
	var flip := Vector2(-1.0 if mirrored else 1.0, -side)
	stones.clear()
	parts.clear()
	var whole := PackedVector2Array()
	for data: Array in PILES[kind]:
		var shape := PackedVector2Array()
		for p: Vector2 in SHAPES[data[0]]:
			shape.append(p.rotated(data[3]) * flip * data[2] * size)
		if flip.x * flip.y < 0.0:
			shape.reverse()
		var middle: Vector2 = data[1] * flip * size
		var stone = get_script().new(at, 1.0)
		stone.set_outline(shape)
		stone.turn = turn
		stone.offset = middle.rotated(turn)
		stones.append(stone)
		var placed := Transform2D(0.0, middle) * shape
		parts.append(placed)
		whole = placed if whole.is_empty() else Geometry2D.merge_polygons(whole, placed)[0]
	set_outline(whole)
	# La grande, mitad en tierra y mitad en el agua, como cualquier roca de la costa.
	at.y = view.bank_y_at(at.x, edge) - side * size * 0.15
	root(side, view.bank_y_at(at.x, edge) - at.y)
	for stone in stones:
		stone.at = view.river_beside(at, stone.offset)
		stone.root(side, view.bank_y_at(stone.at.x, edge) - stone.at.y)


# La piedra que recibe el agua primero.
func lead():
	if stones.is_empty():
		return self
	var first = null
	var least := INF
	for stone in stones:
		for p: Vector2 in stone.outline:
			var along: float = p.x + stone.offset.rotated(-turn).x
			if along < least:
				least = along
				first = stone
	return first


# Si un punto del borde de una de sus piedras queda adentro de otra.
func under_another(p: Vector2, stone) -> bool:
	if stones.is_empty():
		return false
	var here: Vector2 = (stone.offset + p).rotated(-turn)
	for other in stones:
		if other != stone and surface_of(other.outline, here - other.offset.rotated(-turn))[0] < 0.0:
			return true
	return false


# Contorno alrededor de `at`, x río abajo, y hacia la derecha.
func set_outline(shape: PackedVector2Array, real := true) -> void:
	outline = shape
	winding = signf(Solid.area(shape))
	shaped = real
	if real:
		radius = 0.0
		for p in shape:
			radius = maxf(radius, p.length())
	breadth = 0.0
	for i in shape.size():
		if face_normal(i).x < -0.3:
			breadth = maxf(breadth, shape[i].distance_to(shape[(i + 1) % shape.size()]))
	var left := shape[0]
	var right := shape[0]
	for p in shape:
		# A igual ancho gana el punto de más abajo: el agua se despega al final.
		if p.y < left.y - 0.01 or (p.y < left.y + 0.01 and p.x > left.x):
			left = p
		if p.y > right.y + 0.01 or (p.y > right.y - 0.01 and p.x > right.x):
			right = p
	shoulders = Vector2(left.y, right.y)
	shoulder_x = (left.x + right.x) * 0.5
	front = 0.0
	for i in shape.size():
		front += absf(shape[(i + 1) % shape.size()].y - shape[i].y) * facing(i)
	blunt = smoothstep(0.45, 0.8, front / maxf(1.0, right.y - left.y)) # Una redonda no llega.


# Cuánto se planta una cara contra la corriente. En una diagonal el agua no se amontona:
# resbala.
func facing(i: int) -> float:
	return smoothstep(0.75, 0.92, -face_normal(i).x)


func rim_point(i: int) -> Vector2:
	return at + outline[i]


func face_normal(i: int) -> Vector2:
	var a := outline[i]
	var b := outline[(i + 1) % outline.size()]
	return (b - a).orthogonal().normalized() * winding


# Distancia de un punto al contorno (negativa adentro) y hacia dónde se sale.
# Punto y dirección en los ejes de la roca.
func surface_from(p: Vector2) -> Array:
	if parts.is_empty():
		return surface_of(outline, p)
	var nearest := []
	for part in parts:
		var found := surface_of(part, p)
		if nearest.is_empty() or found[0] < nearest[0]:
			nearest = found
	return nearest


static func surface_of(shape: PackedVector2Array, p: Vector2) -> Array:
	var spin := signf(Solid.area(shape))
	var best := INF
	var out := Vector2.LEFT
	var deepest := -INF
	var exit := Vector2.LEFT
	for i in shape.size():
		var a := shape[i]
		var b := shape[(i + 1) % shape.size()]
		var normal := (b - a).orthogonal().normalized() * spin
		var height := (p - a).dot(normal)
		if height > deepest:
			deepest = height
			exit = normal
		var gap := p - Geometry2D.get_closest_point_to_segment(p, a, b)
		if gap.length() < best:
			best = gap.length()
			out = gap / best if best > 0.001 else normal
	return [deepest, exit] if deepest <= 0 else [best, out]


# Lo mismo desde el mundo. Las rocas sin contorno propio son un círculo.
func contact(offset: Vector2) -> Array:
	# De lejos alcanza con el círculo que la envuelve.
	if not shaped or offset.length() > radius + 60.0:
		return [offset.length() - radius, offset.normalized() if offset.length() > 0.001 else Vector2.LEFT]
	var found := surface_from(offset.rotated(-turn))
	return [found[0], (found[1] as Vector2).rotated(turn)]


# Hasta dónde se siente la roca aguas arriba. Una cara ancha avisa antes.
func strike_reach() -> float:
	return clampf(breadth * 0.85, 14.0, 72.0)


# La corriente llega a una cara. De frente rebota y se abre (almohada); pasados
# los 45° resbala y se acelera (slide); si es suave, sólo se desvía. Devuelve el
# agua resultante, cuánto hay de almohada y de slide, y hacia dónde rebota.
func strike(offset: Vector2, flow: Vector2, main_speed: float) -> Array:
	var speed := flow.length()
	var found := surface_from(offset.rotated(-turn))
	if found[0] < -3.0:
		return [flow, 0.0, 0.0, Vector2.ZERO] # Adentro de la roca no hay agua que desviar.
	var near := 1.0 - smoothstep(0.0, strike_reach(), maxf(0.0, found[0]))
	var out: Vector2 = (found[1] as Vector2).rotated(turn)
	var into := -flow.dot(out)
	if near <= 0.0 or into <= 0.0 or speed < 0.01:
		return [flow, 0.0, 0.0, Vector2.ZERO]
	var head := into / speed # 1 de frente, 0,7 a 45°, 0 paralelo a la cara.
	var frontal := smoothstep(0.45, 0.95, head)
	var power := smoothstep(0.6, 0.95, speed / main_speed)
	var pillow := frontal * power * smoothstep(12.0, 65.0, breadth)
	var slide := (1.0 - frontal) * power * smoothstep(0.0, 0.35, head)
	var along := Vector2(-out.y, out.x)
	# De frente se abre desde el medio hacia los dos lados; en diagonal sigue de largo.
	var nearest_exit := clampf(offset.dot(along) / maxf(1.0, breadth * 0.35), -1.0, 1.0)
	var onward := signf(flow.dot(along))
	flow += out * into * near * (1.0 + PILLOW_BOUNCE * pillow)
	flow += along * near * (into * lerpf(onward * 0.7, nearest_exit * (1.0 - PILLOW_HOLD * pillow), frontal) + onward * speed * SLIDE_BOOST * slide)
	# Contra una punta o una diagonal casi no se junta espuma: aparece roca abajo.
	return [flow, near * pillow * lerpf(0.25, 1.0, blunt), near * slide, out]


# La clava en una margen. Para el agua cuenta sólo lo que asoma de la orilla, que
# está a `shore` del centro de la roca.
func root(side: int, shore := 0.0) -> void:
	rooted = side
	fixed = true
	var tip := outline[0]
	for p in outline:
		if -side * p.y > -side * tip.y:
			tip = p
	shoulders = Vector2(minf(shore, tip.y - 1.0), tip.y) if side < 0 else Vector2(tip.y, maxf(shore, tip.y + 1.0))
	shoulder_x = tip.x
	blunt = smoothstep(0.45, 0.8, front / (shoulders.y - shoulders.x)) # Sólo lo que está en el agua.


# Cuánto angosta el cauce en cada sección: el agua empieza a juntarse antes de la
# punta, y detrás el chorro se abre de a poco.
func pinch(s: float) -> float:
	var wide := shoulders.y - shoulders.x
	var x := s - at.x - shoulder_x
	return smoothstep(-wide * 1.1, -10.0, x) * (1.0 - smoothstep(30.0, 30.0 + wide * 1.4, x))


# Distancia, a lo ancho del río, desde el costado de la roca. Negativa adentro.
func beside(y: float) -> float:
	return maxf(at.y + shoulders.x - y, y - at.y - shoulders.y)


# Hasta dónde llega la roca río abajo, a cierta distancia del eje.
func rear(y: float) -> float:
	var level := clampf(y - at.y, shoulders.x, shoulders.y)
	var far := -INF
	for i in outline.size():
		var a := outline[i]
		var b := outline[(i + 1) % outline.size()]
		if level >= minf(a.y, b.y) - 0.01 and level <= maxf(a.y, b.y) + 0.01:
			far = maxf(far, maxf(a.x, b.x) if absf(b.y - a.y) < 0.02 else lerpf(a.x, b.x, (level - a.y) / (b.y - a.y)))
	return at.x + far


# Una roca que parte un escalón junta el agua a sus dos costados: 1 en el medio
# de cada chorro.
func jet(p: Vector2) -> float:
	if ledge <= 0.0:
		return 0.0
	var along := p.x - at.x
	var out := beside(p.y)
	return (smoothstep(-radius * 1.2, radius * 0.2, along) * (1.0 - smoothstep(radius, radius * 2.8, along))
		* smoothstep(-radius * 0.3, radius * 0.15, out) * (1.0 - smoothstep(radius * 0.4, radius * 1.2, out)))


func follow_coast(side: float, bank: Callable) -> void:
	coast_side = side
	coast_at = bank
	var edge := at.y + (shoulders.y if side > 0 else shoulders.x)
	coast_gap = edge - float(bank.call(at.x + shoulder_x))


func wake_point(t: float, side: float) -> Vector2:
	# Nace en los hombros, a los costados de la roca, no en su cara trasera.
	var half := (shoulders.y - shoulders.x) * 0.5
	var width := lerpf(half, 0.0 if flanked else half * 1.13, t)
	var x := at.x + shoulder_x + wake_length() * t
	if bypass_side != 0:
		# Roca de canal: la estela sigue al bloque, no a la costa.
		return Vector2(x, at.y + (shoulders.x + shoulders.y) * 0.5 + side * width)
	var shore_edge := float(coast_at.call(x)) + coast_gap
	return Vector2(x, shore_edge + (side - coast_side) * width)


func progress(x: float) -> float:
	return (x - at.x - shoulder_x) / wake_length()


# El largo sigue al ancho que la roca le opone al agua, no a su tamaño total.
func wake_length() -> float:
	return (shoulders.y - shoulders.x) * (2.0 if rooted else 3.3) - shoulder_x


func shelter(p: Vector2) -> float:
	var t := progress(p.x)
	if t < 0 or t >= 1:
		return 0
	var center := wake_point(t, 0).y
	var width := maxf(0.001, wake_point(t, 1).y - center)
	# Junto a la roca el retorno es angosto y la mezcla con la corriente, ancha.
	# Si el retorno ocupara todo el ancho, atraparía para siempre lo que flota.
	var core := lerpf(0.27, 0.6, t)
	return (1.0 - smoothstep(core, 1, absf(p.y - center) / width)) * (1.0 - smoothstep(0.78, 1, t))


func eddyline_strength(t: float) -> float:
	# En la punta la línea se deshace; si no, el freno se cortaría de golpe.
	return lerpf(0.05, 0.78, smoothstep(0, 1, t)) * (1.0 - smoothstep(0.9, 1.0, t))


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
	var crossed := eased_crossing(outside, band) - eased_crossing(next, band)
	return side * maxf(0, crossed) * eddyline_strength(t)


# Lo recorrido dentro de la línea. El freno crece y se apaga de a poco, en el
# doble de ancho, pero el total perdido al cruzarla es el mismo: 2 × band.
func eased_crossing(distance: float, band: float) -> float:
	var x := clampf(distance, -2.0 * band, 2.0 * band)
	return x * 0.5 + band / PI * sin(PI * x / (2.0 * band))


# Aproximar el casco con una cápsula alineada con la proa, no con la pantalla.
func separation(center: Vector2, boat: Vector2, heading: float) -> Vector2:
	var axis := Vector2.from_angle(heading)
	if shaped:
		var tail := boat - center - axis * 24
		var nose := boat - center + axis * 26
		return face_separation(tail, nose) if parts.is_empty() else pile_separation(tail, nose)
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


# En un montón la aparta primero la piedra que más la pisa, y después las otras.
func pile_separation(tail: Vector2, nose: Vector2) -> Vector2:
	var total := Vector2.ZERO
	for pass_by in 12:
		var most := Vector2.ZERO
		for part in parts:
			var push := face_separation(tail + total, nose + total, part)
			if push.length() > most.length():
				most = push
		total += most
		if most.length() < 0.002:
			break
	return total


# La misma cápsula contra las caras de verdad: así se puede resbalar por ellas.
func face_separation(tail: Vector2, nose: Vector2, shape := PackedVector2Array()) -> Vector2:
	if shape.is_empty():
		shape = outline
	tail = tail.rotated(-turn)
	nose = nose.rotated(-turn)
	var spin := signf(Solid.area(shape))
	var gap := INF
	var push := Vector2.ZERO
	var crossed: bool = surface_of(shape, tail)[0] <= 0.0 or surface_of(shape, nose)[0] <= 0.0
	var shallow := -INF
	var exit := Vector2.LEFT
	for i in shape.size():
		var a := shape[i]
		var b := shape[(i + 1) % shape.size()]
		var pair := Geometry2D.get_closest_points_between_segments(tail, nose, a, b)
		var delta := pair[0] - pair[1]
		if delta.length() < gap:
			gap = delta.length()
			push = delta
		var normal := (b - a).orthogonal().normalized() * spin
		var height := minf((tail - a).dot(normal), (nose - a).dot(normal))
		if height > shallow:
			shallow = height
			exit = normal
	if crossed or gap < 0.001:
		return (exit * (11.0 - shallow)).rotated(turn)
	return (push / gap * (11.0 - gap)).rotated(turn) if gap < 11.0 else Vector2.ZERO


# Dónde queda un punto respecto del borde del reparo: distancia (negativa
# adentro), cuánto se nota y hacia dónde corre el borde. Sólo para dibujar.
func eddyline(p: Vector2) -> Dictionary:
	var t := progress(p.x)
	if t < 0.0 or t >= 1.0:
		return {}
	var center := wake_point(t, 0).y
	var side := 1.0 if p.y >= center else -1.0
	var edge := wake_point(t, side)
	var along := wake_point(minf(t + 0.02, 1.0), side) - wake_point(maxf(t - 0.02, 0.0), side)
	return {
		"distance": side * (p.y - edge.y),
		"strength": clampf(radius / 18.0, 0.4, 1.0) * smoothstep(-0.01, 0.02, t) * (1.0 - smoothstep(0.7, 1.0, t)),
		"along": along.normalized(),
	}


# `spot` es dónde cae en pantalla el centro de la roca.
func draw_body(view, spot: Vector2, on: Node2D = view) -> void:
	if not body:
		body = Solid.build_pile(view, stones) if stones else solid_in(view).build_body(view, self)
	on.draw_mesh(body, null, Transform2D(0.0, spot))


# El volumen completo, de la cima al lecho. Se arma una vez, ya en su lugar.
func solid_in(view) -> Solid:
	if not solid:
		solid = Solid.new(view, self)
	return solid
