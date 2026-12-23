extends RefCounted

# Testigos visuales: cambiar su dibujo por espuma no cambia el agua.
class Streak:
	var source: Vector2 # Coordenadas del río.
	var p: Vector2
	var head: Vector2 # Suelo del mundo; se proyecta sólo al dibujar.
	var tail: Vector2
	var length: float
	var age: float
	var life: float

	func restart(view) -> void:
		p = source
		head = view.river_point(p.x, p.y)
		tail = head
		age = 0.0


var marks: Array[Streak] = []
var rng := RandomNumberGenerator.new()
const SPACING := 92.0
const VISIBLE_REACH := 1600.0


func reset(view) -> void:
	marks.clear()
	rng.seed = 1907
	for i in ceili(view.REACH_LENGTH / SPACING):
		var s := minf(view.REACH_LENGTH - 1.0, (i + rng.randf_range(0.1, 0.9)) * SPACING)
		var left: float = view.bank_y_at(s, view.FAR_EDGE)
		var right: float = view.bank_y_at(s, view.NEAR_EDGE)
		var y := lerpf(left, right, rng.randf_range(0.07, 0.93))
		if i % 3 == 0:
			var deep: Vector2 = view.Bed.deep_band(view, s, left, right)
			y = rng.randf_range(deep.x, deep.y)
		add_mark(view, Vector2(s, y))
	# Un reparo pequeño también necesita testigos a ambos lados del giro.
	if view.probe and view.probe.uniform:
		return
	var field = view.probe.field if view.probe else view.water
	for eddy in field.eddies:
		for u: Vector2 in [Vector2(-0.4, -0.5), Vector2(0.4, -0.6), Vector2(-0.2, 0.65)]:
			add_mark(view, eddy.point_at(u))


func add_mark(view, source: Vector2) -> void:
	var mark := Streak.new()
	mark.source = source
	mark.length = rng.randf_range(7.0, 13.0)
	mark.life = rng.randf_range(2.4, 4.3)
	mark.restart(view)
	mark.age = rng.randf() * mark.life
	marks.append(mark)


func advance(view, dt: float, focus: float) -> void:
	for mark in marks:
		var distance := absf(mark.source.x - focus)
		if not view.probe:
			distance = minf(distance, view.REACH_LENGTH - distance)
		if distance > VISIBLE_REACH:
			continue
		mark.age += dt
		if mark.age >= mark.life:
			mark.restart(view)
		var next: Vector2 = view.surface_step(mark.p, dt)
		if next.x < 0 or next.x >= view.REACH_LENGTH:
			mark.restart(view)
			continue
		mark.p = next
		mark.head = view.river_point(next.x, next.y)
		mark.tail = mark.head + (mark.tail - mark.head).limit_length(mark.length)


func draw(view, origin: Vector2) -> void:
	var viewport: Rect2 = view.get_viewport_rect().grow(16)
	var camera_transform: Transform2D = view.get_global_transform_with_canvas()
	for mark in marks:
		var head: Vector2 = view.iso(origin + mark.head, 0)
		if not viewport.has_point(camera_transform * head) or mark.tail.distance_squared_to(mark.head) < 1:
			continue
		var fade := smoothstep(0, 0.35, mark.age) * smoothstep(0, 0.55, mark.life - mark.age)
		view.draw_line(view.iso(origin + mark.tail, 0), head, Color(1, 1, 1, 0.76 * fade), 1.5, true)
