@tool
extends RefCounted

# El cauce que pide el mapa: una lista de tramos, río abajo. Cada uno es
# [largo, grados que dobla, cuánto se corre de costado]. Negativo es hacia la izquierda.
# Da el lugar en el mundo de cada punto del río: distancia río abajo y a lo ancho.
class Stretch extends RefCounted:
	var from: float
	var to: float
	var length: float
	var turn: float # Radianes.
	var shift: float
	var origin: Vector2
	var angle: float # Rumbo al empezar.
	var aside: float # Corrimiento que ya traía.
	var radius: float

	func _init(data: Array, start: float, at: Vector2, heading: float, moved: float) -> void:
		length = data[0]
		from = start
		to = start + length
		turn = deg_to_rad(data[1])
		shift = data[2] if data.size() > 2 else 0.0
		origin = at
		angle = heading
		aside = moved
		radius = length / absf(turn) if turn else INF

	func heading(s: float) -> float:
		return angle + turn * clampf((s - from) / length, 0.0, 1.0)

	func middle(s: float) -> Vector2:
		if turn == 0.0:
			return origin + Vector2.from_angle(angle) * (s - from)
		var bend := signf(turn) * radius
		var now := heading(s)
		return origin + bend * Vector2(sin(now) - sin(angle), cos(angle) - cos(now))

	func across(s: float) -> float:
		return aside + shift * smoothstep(from, to, s) if shift else aside


var stretches: Array[Stretch] = []
var turns: Array[Stretch] = [] # Los que doblan.
var length := 0.0
var last := 0


func _init(data: Array) -> void:
	var at := Vector2.ZERO
	var heading := 0.0
	var moved := 0.0
	for entry: Array in data:
		var stretch := Stretch.new(entry, length, at, heading, moved)
		stretches.append(stretch)
		if stretch.turn:
			turns.append(stretch)
		length = stretch.to
		at = stretch.middle(length)
		heading = stretch.heading(length)
		moved += stretch.shift


func stretch_at(s: float) -> Stretch:
	while last > 0 and s < stretches[last].from:
		last -= 1
	while last < stretches.size() - 1 and s >= stretches[last].to:
		last += 1
	return stretches[last]


func angle(s: float) -> float:
	return stretch_at(s).heading(s)


func point(s: float, y: float) -> Vector2:
	var stretch := stretch_at(s)
	return stretch.middle(s) + Vector2.from_angle(stretch.heading(s) + PI / 2) * (stretch.across(s) + y)


func across(s: float) -> float:
	return stretch_at(s).across(s)


# Hacia dónde va el medio del cauce.
func tangent(s: float) -> Vector2:
	var stretch := stretch_at(s)
	var ahead := Vector2.from_angle(stretch.heading(s))
	if stretch.shift:
		ahead += ahead.orthogonal() * (stretch.across(s + 0.5) - stretch.across(s - 0.5))
		return ahead.normalized()
	return ahead


# Una velocidad del mundo, en distancia río abajo y a lo ancho.
func rate(p: Vector2, v: Vector2) -> Vector2:
	var stretch := stretch_at(p.x)
	var ahead := Vector2.from_angle(stretch.heading(p.x))
	var curvature := stretch.turn / stretch.length
	var along := v.dot(ahead) / (1.0 - curvature * (stretch.across(p.x) + p.y))
	var slant := stretch.across(p.x + 0.5) - stretch.across(p.x - 0.5) if stretch.shift else 0.0
	return Vector2(along, ahead.cross(v) - slant * along)


# Cuánto dobla ahí el cauce, en radianes por unidad.
func bending(s: float) -> float:
	return angle_difference(tangent(s - 5.0).angle(), tangent(s + 5.0).angle()) / 10.0
