@tool
extends Node2D

## Unidades de suelo por segundo.
@export_range(20.0, 180.0, 1.0) var current_speed := 75.0
## Fracción de la corriente principal que retorna por la bahía.
@export_range(0.02, 0.25, 0.01) var eddy_return_ratio := 0.10
@export_range(30.0, 240.0, 5.0) var turn_degrees_per_second := 100.0
@export_range(20.0, 150.0, 5.0) var paddle_speed := 84.0
const BEND_START := 1720.0
const RADIUS := 520.0
const ANGLE := 80.0 * PI / 180.0
const ARC := RADIUS * ANGLE
const EXIT_RUN := 900.0
const BEND_LENGTH := ARC * 2 + EXIT_RUN
const RIGHT_START := BEND_START + BEND_LENGTH + 280.0
const REACH_LENGTH := RIGHT_START + BEND_LENGTH
# Mirando río abajo (+x), la margen izquierda es -y y la derecha +y.
# Estos mismos perfiles definen el dibujo y hasta dónde puede entrar el kayak.
const FAR_EDGE := [
	Vector2(0, -166), Vector2(260, -151), Vector2(590, -160), Vector2(930, -153),
	Vector2(1030, -155), Vector2(1100, -201), Vector2(1160, -222), Vector2(1220, -209),
	Vector2(1300, -167), Vector2(1360, -156), Vector2(1500, -152), Vector2(1620, -160)
]
const NEAR_EDGE := [
	Vector2(0, 157), Vector2(245, 163), Vector2(315, 154),
	Vector2(780, 158), Vector2(1040, 165), Vector2(1310, 153), Vector2(1560, 161)
]
const HULL_CLEARANCE := 42.0
const Rock := preload("res://scenes/river_rock.gd")
const Bed := preload("res://scenes/river_bed.gd")
const Field := preload("res://scenes/river_current.gd")
var water: Field
var discharge_index := 0
var boulder := Rock.new(Vector2(1540, 0), 35, false, 1)
var bed_mesh: ArrayMesh
var rocks: Array[Rock] = [
	Rock.new(Vector2(90, 52), 8),
	Rock.new(Vector2(155, -64), 15, true),
	Rock.new(Vector2(277, 62), 9),
	Rock.new(Vector2(335, -95), 45),
	Rock.new(Vector2(665, 83), 25),
	Rock.new(Vector2(825, -60), 8),
	Rock.new(Vector2(985, 118), 54), # Base encastrada en la margen derecha.
	Rock.new(Vector2(1410, -77), 38),
	Rock.new(Vector2(1448, -127), 12, true),
]
var return_travel := 0.0
const Hull := preload("res://scenes/river_hull.gd")
const Craft := preload("res://scenes/river_craft.gd")
var hull := Hull.new()
var craft := Craft.new()
const Model := preload("res://scenes/craft_model.gd")
var model: Model
var downstream: float:
	get:
		return hull.downstream
	set(value):
		hull.downstream = value
var cross_stream: float:
	get:
		return hull.cross_stream
	set(value):
		hull.cross_stream = value
var paddle_velocity: Vector2:
	get:
		return hull.paddle_velocity
	set(value):
		hull.paddle_velocity = value
var heading: float:
	get:
		return hull.heading
	set(value):
		hull.heading = value
var foam_offset := 0.0
@onready var camera: Camera2D = $FollowCamera
@onready var look_ahead: Vector2 = camera.position
const Probe := preload("res://scenes/current_probe.gd")
const BendWater := preload("res://scenes/bend_water.gd")
var bends: BendWater
const Streaks := preload("res://scenes/surface_streaks.gd")
const BUOY_COLORS := [Color("#ffc45c"), Color.WHITE, Color("#ff84a9")]
var probe: Probe
var streaks: Streaks


func _unhandled_key_input(event: InputEvent) -> void:
	if Engine.is_editor_hint() or not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode == KEY_B:
		if probe:
			probe = null
			camera.position = iso(boat_position(), 0) + look_ahead
			show_navigation_title()
		else:
			probe = Probe.new()
			probe.release(self)
	elif probe and event.keycode == KEY_R:
		probe.release(self)
	elif probe and event.keycode == KEY_T:
		probe.full_river = not probe.full_river
		probe.release(self)
	elif probe and not probe.uniform and event.keycode == KEY_C:
		probe.kind = ((probe.kind + 1) % Probe.LABELS.size()) as Probe.Case
		probe.release(self)
	elif probe and event.keycode in [KEY_1, KEY_2, KEY_3]:
		probe.followed = event.keycode - KEY_1
	elif probe and event.keycode == KEY_V:
		probe.uniform = not probe.uniform
		probe.release(self)
	elif event.keycode == KEY_Q and (not probe or not probe.uniform):
		discharge_index = (discharge_index + 1) % Field.DISCHARGE.size()
		if probe:
			probe.release(self)
		else:
			show_navigation_title()
	elif event.keycode == KEY_E:
		get_viewport().set_input_as_handled()
		get_tree().change_scene_to_file.call_deferred("res://scenes/craft_study.tscn")
		return
	elif not probe and event.keycode == KEY_T:
		# Misma suelta corta que la boya central, con el casco sin impulso.
		downstream = short_release()
		cross_stream = (bank_y(FAR_EDGE) + bank_y(NEAR_EDGE)) * 0.5
		paddle_velocity = Vector2.ZERO
		heading = base_velocity(downstream, cross_stream).angle()
		camera.position = iso(boat_position(), 0) + look_ahead
	else:
		return
	if event.keycode not in [KEY_1, KEY_2, KEY_3]:
		streaks.reset(self)
	get_viewport().set_input_as_handled()
	queue_redraw()


func _ready() -> void:
	bed_mesh = Bed.build(self)
	rocks.append(boulder)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7139 # Repetir la misma bajada para comparar las formas.
	var s := BEND_START + rng.randf_range(70, 260)
	while s < REACH_LENGTH - 300:
		var side := -1 if rng.randf() < 0.5 else 1
		rocks.append(Rock.new(Vector2(s, side * rng.randf_range(78, 111)),
			rng.randf_range(13, 36), rng.randf() < 0.5))
		s += rng.randf_range(180, 680)
	for rock in rocks:
		var left := absf(rock.at.y - bank_y_at(rock.at.x, FAR_EDGE))
		var right := absf(rock.at.y - bank_y_at(rock.at.x, NEAR_EDGE))
		rock.follow_coast(-1 if left < right else 1, bank_y_at.bind(FAR_EDGE if left < right else NEAR_EDGE))
		for other in rocks:
			var gap := other.at - rock.at
			var span := rock.radius + other.radius
			if absf(gap.x) < span and absf(gap.x) < absf(gap.y) and absf(gap.y) < span * 1.8:
				rock.flanked = true
				break
	if not Engine.is_editor_hint():
		model = Model.new()
		add_child(model)
		bends = BendWater.new(self)
		water = Field.new()
		water.configure(self, rocks, bends, true)
		streaks = Streaks.new()
		streaks.reset(self)
		show_navigation_title()


func short_release() -> float:
	return BEND_START - 350


func current_anchors() -> Dictionary:
	# Datos de esta S y sus recodos. INF consulta el eje profundo local.
	var axis := {}
	for s: float in [0, 100, 230, 330, 510, 700, 850, 990, 1160, short_release()]:
		axis[s] = INF
	for bend: float in [BEND_START, RIGHT_START]:
		var outside := 1 if bend == BEND_START else -1
		var exit_end := bend + ARC + EXIT_RUN
		for s: float in [bend, bend + ARC, exit_end, bend + BEND_LENGTH]:
			axis[s] = INF
		for s: float in [bend + ARC * 0.62, exit_end + ARC * 0.62]:
			axis[s] = bank_y_at(s, NEAR_EDGE if outside > 0 else FAR_EDGE) - outside * 5.0
			outside = -outside
	return axis


func bay_shelter(p: Vector2) -> float:
	return smoothstep(1030, 1120, p.x) * (1 - smoothstep(1210, 1300, p.x)) * smoothstep(125, 164, -p.y)


func show_navigation_title() -> void:
	$"../HUD/Title".text = "Keep High — Laboratorio del río · Q caudal ×%.2f · T suelta corta" % Field.DISCHARGE[discharge_index]


# Sin remo ni inercia: el dibujo sólo consulta el agua del modo que se ve.
func surface_step(p: Vector2, dt: float) -> Vector2:
	if probe:
		return probe.field.drift(self, p, dt, probe.uniform)
	return water.drift(self, p, dt)


func river_rate(p: Vector2, v: Vector2) -> Vector2:
	if p.x < BEND_START:
		return Vector2(v.x, v.y - channel_slope(p.x) * v.x)
	var tangent := Vector2.from_angle(bend_angle(p.x))
	var s := p.x - (RIGHT_START if p.x >= RIGHT_START else BEND_START)
	var curvature := 0.0
	if s < ARC:
		curvature = -1.0 / RADIUS
	elif s >= ARC + EXIT_RUN and s < BEND_LENGTH:
		curvature = 1.0 / RADIUS
	if p.x >= RIGHT_START:
		curvature = -curvature
	return Vector2(v.dot(tangent) / (1.0 - curvature * p.y), tangent.cross(v))


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	streaks.advance(self, delta, probe.buoys[probe.followed].x if probe else downstream)
	foam_offset = fposmod(foam_offset + flow_at(1160, -174) * delta, 60.0)
	return_travel += current_speed * Field.DISCHARGE[discharge_index] * eddy_return_ratio * delta
	if probe:
		probe.advance(self, delta)
		var watched := probe.buoys[probe.followed]
		camera.position = iso(river_point(watched.x, watched.y), 0) + look_ahead
		var times := PackedStringArray()
		for i in probe.arrivals.size():
			times.append(probe.reading(self, i))
		var mode := "Uniforme" if probe.uniform else "Vena angular · Q caudal ×%.2f" % Field.DISCHARGE[discharge_index]
		var route := "Río completo" if probe.full_river else "Curva izquierda"
		var experiment := "" if probe.uniform else " · C: " + str(Probe.LABELS[probe.kind])
		$"../HUD/Title".text = route + " · T tramo" + experiment + "\n" + mode + " · V comparar · R repetir · B volver\n1–3 seguir boya: izq. %s · centro %s · der. %s" % Array(times)
		queue_redraw()
		return
	hull.advance(self, delta)
	model.advance(hull, delta)
	camera.position = iso(boat_position(), 0) + look_ahead
	queue_redraw()


func channel_y(along: float) -> float:
	var x := fposmod(along, REACH_LENGTH)
	return (100.0 * smoothstep(100, 330, x) - 190.0 * smoothstep(330, 700, x)
		+ 90.0 * smoothstep(700, 990, x))


func channel_slope(x: float) -> float:
	return (channel_y(x + 0.5) - channel_y(x - 0.5))


func boat_position() -> Vector2:
	return hull.position(self)


func bend_angle(s: float) -> float:
	var local_s := s - (RIGHT_START if s >= RIGHT_START else BEND_START)
	var angle := -clampf(local_s / RADIUS, 0, ANGLE) + clampf((local_s - ARC - EXIT_RUN) / RADIUS, 0, ANGLE)
	return -angle if s >= RIGHT_START else angle


func river_point(s: float, across: float) -> Vector2:
	if s <= BEND_START:
		return Vector2(s, channel_y(s) + across)
	var center := Vector2(BEND_START, 0) + bend_offset(s - BEND_START)
	center.x += clampf(s - BEND_START - BEND_LENGTH, 0, RIGHT_START - BEND_START - BEND_LENGTH)
	if s >= RIGHT_START:
		center += bend_offset(s - RIGHT_START) * Vector2(1, -1)
	return center + Vector2.from_angle(bend_angle(s) + PI / 2) * across


func bend_offset(distance: float) -> Vector2:
	var a := clampf(distance / RADIUS, 0, ANGLE)
	var center := RADIUS * Vector2(sin(a), cos(a) - 1)
	var exit_tangent := Vector2.from_angle(-ANGLE)
	center += exit_tangent * clampf(distance - ARC, 0, EXIT_RUN)
	var b := clampf((distance - ARC - EXIT_RUN) / RADIUS, 0, ANGLE)
	center += (RADIUS * Vector2(sin(b), 1 - cos(b))).rotated(-ANGLE)
	return center


## Corriente superficial sin efectos locales, en unidades de mundo/s (no de pantalla).
func base_velocity(along: float, _across: float) -> Vector2:
	if along < BEND_START:
		return current_speed * Vector2(1, channel_slope(along)).normalized()
	return current_speed * Vector2.from_angle(bend_angle(along))


func kayak_water(p: Vector2) -> Vector2:
	return water.velocity(self, fposmod(p.x, REACH_LENGTH), p.y)


func flow_at(along: float, across: float) -> float:
	return kayak_water(Vector2(along, across)).dot(base_velocity(along, across).normalized())


func bank_y(edge: Array) -> float:
	return bank_y_at(downstream, edge)


func bank_y_at(along: float, edge: Array) -> float:
	var start: Vector2 = edge[0]
	var x := start.x + fposmod(along - start.x, REACH_LENGTH)
	for i in range(1, edge.size() + 1):
		var finish: Vector2 = edge[i % edge.size()]
		if i == edge.size():
			finish.x += REACH_LENGTH
		if x <= finish.x:
			return lerpf(start.y, finish.y, inverse_lerp(start.x, finish.x, x))
		start = finish
	return start.y


# Ejes horizontales a ±30°; el eje de altura apunta hacia arriba en pantalla.
# Los tres ejes tienen la misma escala proyectada.
func iso(p: Vector2, height: float) -> Vector2:
	return Vector2((p.x - p.y) * cos(PI / 6), (p.x + p.y) * 0.5 - height)


func surface(outline: PackedVector2Array, height: float, color: Color) -> void:
	var points := PackedVector2Array()
	for p in outline:
		points.append(iso(p, height))
	draw_colored_polygon(points, color)


func wall(a: Vector2, b: Vector2, low: float, high: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([
		iso(a, low), iso(b, low), iso(b, high), iso(a, high)
	]), color)


func _draw() -> void:
	# Cauce en coordenadas del suelo: x avanza río abajo, y cruza el río.
	# Tramos idénticos a ambos lados: al envolver la posición no salta el paisaje.
	var far_bank := PackedVector2Array()
	var near_bank := PackedVector2Array()
	var visible_rocks: Array = rocks if not probe else ([] if probe.uniform else probe.field.rocks)
	# Fondo, roca sumergida, espuma y finalmente objetos emergidos.
	if bed_mesh:
		for reach in range(-1, 2):
			var origin := reach * river_point(REACH_LENGTH, 0)
			draw_mesh(bed_mesh, null, Transform2D(0.0, iso(origin, 0)))
		for reach in range(-1, 2):
			var origin := reach * river_point(REACH_LENGTH, 0)
			if probe and reach != 0:
				continue
			for rock: Rock in visible_rocks:
				if rock_visible(rock, origin):
					rock.draw_submerged(self, origin)
	for reach in range(-1, 2):
		var origin := reach * river_point(REACH_LENGTH, 0)
		if streaks and (not probe or reach == 0):
			streaks.draw(self, origin)
		if not probe or reach == 0:
			for rock: Rock in visible_rocks:
				if rock_visible(rock, origin):
					rock.draw_water(self, origin, return_travel)
		# Espuma tenue en el núcleo: se mueve con el mismo retorno que el bote.
		var show_bay := not probe or (not probe.uniform and probe.field.bay.is_valid() and reach == 0)
		for i in (4 if show_bay else 0):
			var phase := fposmod(foam_offset + 15.0 * i, 60.0)
			var p := iso(origin + Vector2(1130 + phase, -168 - (i % 3) * 4), 0)
			var alpha := 0.5 * sin(PI * phase / 60.0)
			draw_line(p, p + iso(Vector2(8, 0), 0), Color(0.8, 0.94, 0.91, alpha), 2, true)
		append_bank(far_bank, FAR_EDGE, origin)
		append_bank(near_bank, NEAR_EDGE, origin)
	var land := PackedVector2Array([Vector2(far_bank[0].x, -10000), Vector2(far_bank[-1].x, -10000)])
	for i in range(far_bank.size() - 1, -1, -1):
		land.append(far_bank[i])
	surface(land, 28, Color("#526548"))
	for i in range(far_bank.size() - 1):
		var tangent := (far_bank[i + 1] - far_bank[i]).normalized()
		if iso(tangent, 0).x <= 0.001:
			continue
		wall(far_bank[i], far_bank[i + 1], 0, 28,
			Color("#806b51").lerp(Color("#a68b69"), clampf(0.35 + tangent.y, 0, 1)))

	# La cubierta y la línea de flotación son dos planos distintos.
	if probe:
		if not probe.uniform and probe.field.bends:
			probe.field.bends.eddy.draw(self)
		for rock: Rock in visible_rocks:
			if rock_visible(rock, Vector2.ZERO):
				rock.draw_body(self, Vector2.ZERO)
		var gate := probe.gate
		draw_line(iso(river_point(gate, bank_y_at(gate, FAR_EDGE)), 0),
			iso(river_point(gate, bank_y_at(gate, NEAR_EDGE)), 0), Color(1, 1, 1, 0.6), 2)
		for i in probe.buoys.size():
			var p := probe.buoys[i]
			var pos := iso(river_point(p.x, p.y), 0)
			draw_circle(pos, 7, Color("#213439"))
			draw_circle(pos, 5, BUOY_COLORS[i])
	else:
		draw_rocks_by_depth(false)
		draw_boat()
		draw_rocks_by_depth(true)

	for i in range(near_bank.size() - 1):
		if iso(near_bank[i + 1] - near_bank[i], 0).x < -0.001:
			wall(near_bank[i], near_bank[i + 1], 0, 10, Color("#806b51"))
	near_bank.append_array(PackedVector2Array([Vector2(near_bank[-1].x, 10000), Vector2(near_bank[0].x, 10000)]))
	surface(near_bank, 10, Color("#627656"))


func draw_boat() -> void:
	if model:
		model.draw(self, hull)
	else:
		craft.draw(self, hull) # Vista previa en el editor.


func draw_rocks_by_depth(in_front: bool) -> void:
	for reach in range(-1, 2):
		var origin := reach * river_point(REACH_LENGTH, 0)
		for rock in rocks:
			if not rock_visible(rock, origin):
				continue
			var center := origin + river_point(rock.at.x, rock.at.y)
			if (iso(center, 0).y > iso(boat_position(), 0).y) == in_front:
				rock.draw_body(self, origin)


func rock_visible(rock: Rock, origin: Vector2) -> bool:
	var pos := iso(origin + river_point(rock.at.x, rock.at.y), 0)
	return get_viewport_rect().grow(rock.radius * 12.0).has_point(get_global_transform_with_canvas() * pos)


func append_bank(points: PackedVector2Array, edge: Array, origin: Vector2) -> void:
	for i in edge.size():
		var a: Vector2 = edge[i]
		var b: Vector2 = edge[(i + 1) % edge.size()]
		if i + 1 == edge.size():
			b.x += REACH_LENGTH
		var steps := ceili((b.x - a.x) / 32.0) if a.x < 990 or b.x > BEND_START else 1
		for j in steps:
			var p := a.lerp(b, float(j) / steps)
			points.append(origin + river_point(p.x, p.y))
