extends SubViewport

# Modelo 3D del kayak visto con la proyección del río. Se dibuja en una textura
# que la vista 2D coloca en su orden de siempre, entre las rocas de atrás y las
# de adelante. No decide movimiento: lee la pose y la instancia del casco.
const Animations := preload("res://scenes/craft_animations.gd")
const MODEL := "res://assets/craft/craft.glb"
const WATER := preload("res://scenes/craft_water.gdshader")
const BOW := 36.0
const STERN := 32.0
# Altura del modelo, en metros de Blender, que queda al ras del agua.
const WATERLINE := -0.14
# Tamaño del kayakista y su pala respecto del casco, desde el asiento. 1.0 es
# la medida de Blender. El casco no cambia: su largo es el de la física.
const PADDLER_SCALE := 1.0
# Contorno del casco visto de arriba, de proa a popa: posición y medio ancho.
const OUTLINE: Array[Vector2] = [
	Vector2(36, 0), Vector2(35, 2.4), Vector2(33, 3.8), Vector2(30.6, 4.8), Vector2(25.8, 6.2),
	Vector2(19.9, 7.3), Vector2(13.9, 8.0), Vector2(8, 8.3), Vector2(-4, 8.2), Vector2(-10, 7.6),
	Vector2(-16, 6.6), Vector2(-28, 4.4), Vector2(-32, 3.4),
]
# Lado del cuadro, en unidades del río: entra el conjunto con cualquier rumbo.
const FRAME := 128.0
# En la isométrica un eje de largo 1 se ve de 0,816; el río lo dibuja de largo 1.
const AXIS := sqrt(2.0 / 3.0)
const MAX_PIXELS := 1536

# El estudio puede fijar una instancia para revisarla sin jugarla.
var preview := &""
var pivot := Node3D.new()
var player: AnimationPlayer
var current := &""
var last_phase := 0.0
# Cómo lo acomoda la superficie: altura, cabeceo y rolido.
const RIDE_TIME := 0.14 # Segundos que tarda el casco en seguir al agua.
const ROLL_SHARE := 0.6 # Todavía no vuelca: acusa sólo una parte del costado.
var lift := 0.0
var pitch := 0.0
var roll := 0.0
var materials: Array[ShaderMaterial] = []


func _init() -> void:
	own_world_3d = true
	transparent_bg = true
	msaa_3d = Viewport.MSAA_4X
	size = Vector2i(256, 256)
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(pivot)
	add_camera()
	add_light()
	add_model()


func add_camera() -> void:
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = FRAME * AXIS
	camera.near = 1.0
	camera.far = 600.0
	# x del río es X, y es Z y la altura es Y.
	camera.look_at_from_position(Vector3.ONE * 170.0, Vector3.ZERO)
	add_child(camera)


func add_light() -> void:
	var sun := DirectionalLight3D.new()
	sun.look_at_from_position(Vector3(-0.2, 1.0, 0.7), Vector3.ZERO)
	sun.light_energy = 0.75
	add_child(sun)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color("#dfeaf0")
	world.environment.ambient_light_energy = 0.5
	add_child(world)


func add_model() -> void:
	var model: Node3D = load(MODEL).instantiate()
	# Las puntas del casco coinciden con las que usa la física.
	var hull_mesh: MeshInstance3D = model.get_node("Hull")
	var box := outline(hull_mesh, model.transform * hull_mesh.transform)
	var units := (BOW + STERN) / box.size.x
	model.scale = Vector3.ONE * units
	model.position = Vector3(BOW - box.end.x * units, -WATERLINE * units, -box.get_center().z * units)
	model.get_node("Kayakista").scale *= PADDLER_SCALE
	pivot.add_child(model)
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			var source := mesh.mesh.surface_get_material(i) as BaseMaterial3D
			var material := ShaderMaterial.new()
			material.shader = WATER
			material.set_shader_parameter("tint", source.albedo_color if source else Color.WHITE)
			mesh.set_surface_override_material(i, material)
			materials.append(material)
	player = model.find_children("*", "AnimationPlayer", true, false)[0]
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL


# Caja de los vértices ya girados: la del AABB girado queda más larga.
static func outline(mesh: MeshInstance3D, to_space: Transform3D) -> AABB:
	var points := to_space * mesh.mesh.get_faces()
	var box := AABB(points[0], Vector3.ZERO)
	for point in points:
		box = box.expand(point)
	return box


func advance(hull, delta: float) -> void:
	var wanted: StringName = preview if preview else hull.instance
	var entry: Dictionary = Animations.TABLE.get(wanted, {})
	if entry.is_empty() or not player.has_animation(entry.animation):
		if wanted != current:
			push_warning("La instancia «%s» no tiene animación; sigue la anterior." % wanted)
			current = wanted
		player.advance(delta)
		return
	var phased: bool = entry.phase != &"" and not preview
	var length: float = player.get_animation(entry.animation).length
	if wanted != current:
		current = wanted
		player.play(entry.animation, entry.fade)
		if phased:
			last_phase = hull.get(entry.phase)
			player.seek(last_phase / TAU * length)
	if phased:
		var phase: float = hull.get(entry.phase)
		delta = fposmod(phase - last_phase, TAU) / TAU * length
		last_phase = phase
	player.advance(delta)


# Sigue la altura del agua bajo la proa, la popa y los costados.
func ride(view, hull, delta: float) -> void:
	var center: Vector2 = hull.position(view)
	var level := func(x: float, y: float) -> float:
		return view.relief(center, center + Vector2(x, y).rotated(hull.heading))
	var bow: float = level.call(26.0, 0.0)
	var stern: float = level.call(-24.0, 0.0)
	var share := 1.0 - exp(-delta / RIDE_TIME)
	lift = lerpf(lift, (bow + stern) * 0.25 + level.call(0.0, 0.0) * 0.5, share)
	pitch = lerpf(pitch, atan((bow - stern) / 50.0), share)
	roll = lerpf(roll, atan((level.call(0.0, -8.0) - level.call(0.0, 8.0)) / 16.0) * ROLL_SHARE, share)


func draw_shadow(view, hull, on) -> void:
	var points := PackedVector2Array()
	for side: float in [1.0, -1.0]:
		for i in range(OUTLINE.size()) if side > 0.0 else range(OUTLINE.size() - 1, 0, -1):
			var local := Vector2(OUTLINE[i].x, OUTLINE[i].y * side) * 1.04
			var spot: Vector2 = hull.position(view) + local.rotated(hull.heading)
			points.append(view.iso(spot, 0.0))
	# En una caída el contorno puede plegarse sobre sí mismo: ahí no hay sombra.
	if not Geometry2D.triangulate_polygon(points).is_empty():
		on.draw_colored_polygon(points, Color(0.05, 0.12, 0.14, 0.28))


# `on` es sobre qué se dibuja, si no es la vista misma.
func draw(view, hull, on = view) -> void:
	draw_shadow(view, hull, on)
	pivot.basis = Basis(Vector3.UP, -hull.heading) * Basis(Vector3.BACK, pitch) * Basis(Vector3.RIGHT, roll)
	for material in materials:
		material.set_shader_parameter("water_up", pivot.basis.y)
	# Un píxel del cuadro por píxel de pantalla, también al acercar la cámara.
	var zoom: float = (view.get_viewport().get_screen_transform() * view.get_global_transform_with_canvas()).get_scale().x
	var pixels := clampi(ceili(FRAME * zoom), 64, MAX_PIXELS)
	if size.x != pixels:
		size = Vector2i(pixels, pixels)
	var center: Vector2 = view.iso(hull.position(view), lift)
	on.draw_texture_rect(get_texture(), Rect2(center - Vector2.ONE * FRAME * 0.5, Vector2.ONE * FRAME), false)
