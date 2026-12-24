@tool
extends Node2D

# Lo que queda debajo de todo: el fondo y, encima, la piel del agua en
# movimiento. Sólo consulta el campo; no cambia por dónde va nada.
const SHADER := preload("res://scenes/river_surface.gdshader")
const STEP := 14.0 # Distancia entre secciones de la malla.
const ROWS := 25
const TOP_SPEED := 120.0
const SIGHT := 1600.0
const Sunken := preload("res://scenes/river_rock_sunken.gd")
var bed: ArrayMesh
var bases: ArrayMesh # Lo hundido de las rocas, sobre el fondo y bajo el agua.
var skin: ArrayMesh
var layer := Node2D.new()
var shown_field
var near_reaches := [0] # Repeticiones del tramo que alcanza a ver la cámara.


func _init() -> void:
	show_behind_parent = true
	var paint := ShaderMaterial.new()
	paint.shader = SHADER
	paint.set_shader_parameter("top_speed", TOP_SPEED)
	paint.set_shader_parameter("noise", make_noise())
	layer.material = paint
	layer.draw.connect(draw_skin)
	add_child(layer)


static func make_noise() -> ImageTexture:
	var source := FastNoiseLite.new()
	source.seed = 1907
	source.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	source.frequency = 0.028
	source.fractal_type = FastNoiseLite.FRACTAL_NONE
	return ImageTexture.create_from_image(source.get_seamless_image(256, 256))


# El caudal multiplica todo el campo por igual: se guarda a ×1 y se acelera el
# reloj, sin rehacer la malla.
func advance(view, delta: float) -> void:
	var focus: float = view.probe.buoys[view.probe.followed].x if view.probe else view.downstream
	var near := [0]
	if focus < SIGHT:
		near.append(-1)
	if focus > view.REACH_LENGTH - SIGHT:
		near.append(1)
	if near != near_reaches:
		near_reaches = near
		queue_redraw()
		layer.queue_redraw()
	var paint: ShaderMaterial = layer.material
	var last: float = paint.get_shader_parameter("flow_time") if paint.get_shader_parameter("flow_time") != null else 0.0
	paint.set_shader_parameter("flow_time", last + delta * discharge(view))


func discharge(view) -> float:
	return 1.0 if view.probe and view.probe.uniform else view.Field.DISCHARGE[view.discharge_index]


# Rehacer sólo si el modo muestra otra agua.
func refresh(view) -> void:
	var field = null if view.probe and view.probe.uniform else (view.probe.field if view.probe else view.water)
	if skin and is_same(field, shown_field):
		return
	shown_field = field
	skin = build_skin(view, field)
	layer.queue_redraw()
	place_bases(view)


func place_bases(view) -> void:
	var shown: Array = view.shore_stones + view.rocks
	if view.probe:
		shown = [] if view.probe.uniform else view.probe.field.rocks
	bases = Sunken.new().build(view, shown)
	queue_redraw()


func build_skin(view, field) -> ArrayMesh:
	var points := PackedVector2Array()
	var ground := PackedVector2Array()
	var colors := PackedColorArray()
	var lines := PackedFloat32Array()
	var foam := PackedFloat32Array() # Almohada, slide, fuerza de la corriente y si es la franja de una roca.
	var indices := PackedInt32Array()
	var sections := ceili(view.REACH_LENGTH / STEP)
	var ratio := discharge(view)
	for i in sections + 1:
		var s: float = view.REACH_LENGTH * i / sections
		var at := minf(s, view.REACH_LENGTH - 0.01)
		var left: float = view.bank_y_at(at, view.FAR_EDGE)
		var right: float = view.bank_y_at(at, view.NEAR_EDGE)
		for row in ROWS:
			var y := lerpf(left, right, row / float(ROWS - 1))
			var p: Vector2 = view.river_point(s, y)
			var flow: Vector2 = field.velocity(view, at, y) if field else view.base_velocity(at, y)
			foam.append_array(PackedFloat32Array([field.struck.x, field.struck.y, field.rush, 0.0] if field else [0.0, 0.0, 0.0, 0.0]))
			flow = (flow / ratio / TOP_SPEED).limit_length(1.0) * 0.5 + Vector2(0.5, 0.5)
			points.append(view.iso(p, 0))
			ground.append(p)
			colors.append(Color(flow.x, flow.y, minf(y - left, right - y) / 160.0))
			var line := eddyline(view, field, Vector2(at, y))
			lines.append_array(PackedFloat32Array([line.x, line.y, line.z, line.w]))
			if i > 0 and row > 0:
				var k := points.size() - 1
				indices.append_array(PackedInt32Array([k - ROWS - 1, k - ROWS, k, k - ROWS - 1, k, k - 1]))
	if field:
		for rock in field.rocks:
			add_collar(view, field, rock, ratio, points, ground, colors, lines, foam, indices)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = ground
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_CUSTOM0] = lines
	arrays[Mesh.ARRAY_CUSTOM1] = foam
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {},
		(Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		| (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT))
	return mesh


# Franja fina de espuma pegada a las caras que reciben la corriente. La malla del
# río es demasiado gruesa para las piedras chicas: lo que pasa junto a ellas caía
# entre dos puntos. Es sólo dibujo; el empuje sale de `rock.strike`.
func add_collar(view, field, rock, ratio: float, points: PackedVector2Array, ground: PackedVector2Array,
		colors: PackedColorArray, lines: PackedFloat32Array, foam: PackedFloat32Array, indices: PackedInt32Array) -> void:
	var width := clampf(9.0 + rock.radius * 0.25, 11.0, 20.0)
	var size := lerpf(0.8, 1.25, smoothstep(8.0, 60.0, rock.breadth))
	var count: int = rock.outline.size()
	var first := points.size()
	var columns := 0
	for i in count:
		var a: Vector2 = rock.outline[i]
		var b: Vector2 = rock.outline[(i + 1) % count]
		var normal: Vector2 = rock.face_normal(i)
		var before: Vector2 = (normal + rock.face_normal((i + count - 1) % count)).normalized()
		var after: Vector2 = (normal + rock.face_normal((i + 1) % count)).normalized()
		var steps := maxi(2, ceili(a.distance_to(b) / 5.0))
		for j in steps:
			var t := j / float(steps)
			var out := (before.lerp(normal, t * 2.0) if t < 0.5 else normal.lerp(after, t * 2.0 - 1.0)).normalized().rotated(rock.turn)
			var rim := a.lerp(b, t).rotated(rock.turn)
			# De adentro hacia afuera: bajo la roca, junto a la cara y donde se deshace.
			for ring: Vector2 in [Vector2(-0.3, 1.0), Vector2(0.3, 1.0), Vector2(1.0, 0.0)]:
				var p: Vector2 = rock.at + view.river_rate(rock.at, rim + out * width * ring.x)
				var left: float = view.bank_y_at(p.x, view.FAR_EDGE)
				var right: float = view.bank_y_at(p.x, view.NEAR_EDGE)
				var beside: Vector2 = rock.at + view.river_rate(rock.at, rim + out * width * 0.6)
				var flow: Vector2 = field.velocity(view, beside.x, beside.y) / ratio
				var head: float = -field.arriving.normalized().dot(out)
				var cover: float = field.bay_cover(beside)
				for other in field.rocks_near(beside.x):
					if other != rock:
						cover = maxf(cover, other.shelter(beside))
				var strength: float = size * smoothstep(0.0, 0.5, head) * smoothstep(0.1, 0.75, field.rush) * (1.0 - cover)
				var world: Vector2 = view.river_point(p.x, p.y)
				points.append(view.iso(world, 0))
				ground.append(world)
				flow = (flow / TOP_SPEED).limit_length(1.0) * 0.5 + Vector2(0.5, 0.5)
				colors.append(Color(flow.x, flow.y, clampf(minf(p.y - left, right - p.y) / 160.0, 0.0, 1.0)))
				lines.append_array(PackedFloat32Array([1000.0, 0.0, 0.0, 0.0]))
				foam.append_array(PackedFloat32Array([strength * ring.y, 0.0, field.rush, 1.0]))
			columns += 1
	for column in columns:
		var here := first + column * 3
		var next := first + (column + 1) % columns * 3
		for ring in 2:
			indices.append_array(PackedInt32Array([here + ring, here + ring + 1, next + ring + 1, here + ring, next + ring + 1, next + ring]))


# El borde de reparo más cercano a un punto: distancia, cuánto se nota y su
# dirección en el suelo. Estelas de roca, eddies y bahía se marcan igual.
func eddyline(view, field, p: Vector2) -> Vector4:
	var best := {"distance": 1000.0, "strength": 0.0, "along": Vector2.RIGHT}
	if not field:
		return Vector4(1000, 0, 0, 0)
	var found: Array[Dictionary] = []
	for rock in field.rocks_near(p.x):
		found.append(rock.eddyline(p))
	for eddy in field.eddies:
		found.append(eddy.eddyline(p))
	if field.bay.is_valid():
		found.append(view.bay_line(p))
	for line in found:
		if not line.is_empty() and line.strength > 0.0 and absf(line.distance) < absf(best.distance):
			best = line
	var step: Vector2 = best.along
	var ahead: Vector2 = view.river_point(p.x + step.x, p.y + step.y) - view.river_point(p.x - step.x, p.y - step.y)
	ahead = ahead.normalized()
	return Vector4(best.distance, best.strength, ahead.x, ahead.y)


# El tramo se repite: cerca de la costura se dibuja también el vecino.
func draw_reaches(on: Node2D, mesh: ArrayMesh) -> void:
	var view = get_parent()
	for reach: int in [-1, 0, 1] if Engine.is_editor_hint() else near_reaches:
		var origin: Vector2 = reach * view.river_point(view.REACH_LENGTH, 0)
		on.draw_mesh(mesh, null, Transform2D(0.0, view.iso(origin, 0)))


func _draw() -> void:
	if bed:
		draw_reaches(self, bed)
	if bases:
		draw_reaches(self, bases)


func draw_skin() -> void:
	if skin:
		draw_reaches(layer, skin)
