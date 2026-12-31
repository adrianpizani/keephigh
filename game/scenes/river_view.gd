@tool
extends Node2D

## Unidades de suelo por segundo.
@export_range(20.0, 180.0, 1.0) var current_speed := 75.0
## Fracción de la corriente principal que retorna por la bahía.
@export_range(0.02, 0.25, 0.01) var eddy_return_ratio := 0.10
@export_range(30.0, 240.0, 5.0) var turn_degrees_per_second := 100.0
@export_range(20.0, 150.0, 5.0) var paddle_speed := 84.0
## Transparencia del agua: 0 opaca; 1, la más clara. Dice cuánto se ve lo hundido de las rocas.
@export_range(0.0, 1.0, 0.05) var water_clarity := 1.0:
	set(value):
		water_clarity = value
		if surface_layer:
			surface_layer.place_bases(self)
const Map := preload("res://scenes/river_map.gd") # Qué río se arma.
const Course := preload("res://scenes/river_course.gd")
const Vein := preload("res://scenes/river_thread.gd")
const Shelters := preload("res://scenes/river_shelters.gd")
const FAR_EDGE := Map.FAR_EDGE
const NEAR_EDGE := Map.NEAR_EDGE
const LEDGES := Map.LEDGES
const WAVES := Map.WAVES
const HEADLANDS := Map.HEADLANDS
const ROCKY_COAST := Map.ROCKY_COAST
const LEDGE_ROCKS := Map.LEDGE_ROCKS
const SUNKEN_ROCKS := Map.SUNKEN_ROCKS
var course := Course.new(Map.COURSE)
var reach_length := course.length
var thread: Vein # La vena.
var shelters: Shelters
const HULL_CLEARANCE := 42.0
const Slope := preload("res://scenes/river_slope.gd")
const Wave := preload("res://scenes/river_wave.gd")
var slope := Slope.new(reach_length, 160.0, LEDGES, bend_angle)
var ledge_spans := PackedVector2Array() # Entre qué x del mundo está cada escalón.
var ledge_faces: ArrayMesh
var next_step := 0
var far_land: ArrayMesh
var near_land: ArrayMesh
const Rock := preload("res://scenes/river_rock.gd")
const Bed := preload("res://scenes/river_bed.gd")
const Hole := preload("res://scenes/river_hole.gd")
const Field := preload("res://scenes/river_current.gd")
var water: Field
var discharge_index := 0
var boulder := Rock.new(Vector2(1540, 0), 35, false, 1)
const Surface := preload("res://scenes/river_surface.gd")
var surface_layer: Surface
var rocks: Array[Rock] = [
	Rock.new(Vector2(90, 52), 8),
	Rock.new(Vector2(155, -64), 15, true),
	Rock.new(Vector2(277, 62), 9),
	Rock.new(Vector2(335, -95), 45),
	Rock.new(Vector2(1235, 128), 25),
	Rock.new(Vector2(825, -60), 8),
	Rock.new(Vector2(985, 118), 54), # Base encastrada en la margen derecha.
	Rock.new(Vector2(1410, -77), 38),
	Rock.new(Vector2(1448, -127), 12, true),
]
const Hull := preload("res://scenes/river_hull.gd")
var shore_stones: Array[Rock] = []
var flush_rocks: Array[Rock] = [] # Tapadas por el agua: no se chocan.
var hull := Hull.new()
var driver = preload("res://scenes/craft_keyboard.gd").new() # Quien maneja: escribe `hull.orders`.
const Model := preload("res://scenes/craft_model.gd")
var model: Model
var swimmer_model: Model # El kayakista, cuando está fuera del bote.
const Meter := preload("res://scenes/craft_meter.gd")
# A qué ritmo pasa todo: 1 es el real. A Adrian más lento le da tiempo a disfrutar la maniobra.
const PACE := 0.75
const FAR_VIEWS := [1.0, 0.8, 0.65] # Cuánto se aleja la cámara con Z.
var camera_gap := Vector2.ZERO # Lo que le falta a la cámara para llegar a quien sigue.
var followed := false # Si estaba siguiendo al nadador.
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
@onready var camera: Camera2D = $FollowCamera
@onready var look_ahead: Vector2 = camera.position


func _unhandled_key_input(event: InputEvent) -> void:
	if Engine.is_editor_hint() or not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode == KEY_Q:
		discharge_index = (discharge_index + 1) % Field.DISCHARGE.size()
		show_navigation_title()
	elif event.keycode == KEY_E:
		get_viewport().set_input_as_handled()
		Engine.time_scale = 1.0
		get_tree().change_scene_to_file.call_deferred("res://scenes/craft_study.tscn")
		return
	elif event.keycode == KEY_G:
		var run: Vector2 = TEST_RUNS[next_run]
		next_run = (next_run + 1) % TEST_RUNS.size()
		hull.place(run.x, run.y, bend_angle(run.x))
		hull.balance.energy = 1.0
		follow()
	elif event.keycode == KEY_H:
		# Antes de cada escalón, a favor de la corriente.
		var s: float = LEDGES[next_step][0] - 100.0
		next_step = (next_step + 1) % LEDGES.size()
		var deep: Vector2 = Bed.deep_band(self, s, bank_y_at(s, FAR_EDGE), bank_y_at(s, NEAR_EDGE))
		hull.place(s, (deep.x + deep.y) * 0.5, bend_angle(s))
		hull.balance.energy = 1.0
		follow()
	# De prueba: qué tan lejos se mira y qué tan rápido pasa todo.
	elif event.keycode == KEY_Z:
		var next := FAR_VIEWS.find(snappedf(camera.zoom.x, 0.01)) + 1
		camera.zoom = Vector2.ONE * FAR_VIEWS[next % FAR_VIEWS.size()]
		follow()
	elif event.keycode == KEY_T:
		Engine.time_scale = PACE if Engine.time_scale == 1.0 else 1.0
	elif event.keycode == KEY_V and hull.capsize.stage == &"":
		hull.balance.cause = "la tecla V"
		hull.tip_over(-hull.capsize.side) # De prueba: una vez para cada lado.
	else:
		return
	get_viewport().set_input_as_handled()
	queue_redraw()


func _ready() -> void:
	rocks.append(boulder)
	place_headlands()
	thread = Vein.new(self)
	shelters = Shelters.new(self)
	place_test_rocks()
	place_ledge_rocks()
	place_sunken_rocks()
	place_piles()
	scatter_rocks()
	# Cada roca con su silueta. Las diagonales llevan el agua hacia el canal y las
	# piedritas son redondas. El bloque central también: no debe frenar la vena.
	var kinds := ["diagonal", "ancha", "cuña", "larga", "redonda"]
	var next_kind := 0
	for rock in rocks:
		if rock.shaped:
			continue
		if rock == boulder or rock.radius < 12.0:
			rock.take_shape("redonda")
			continue
		rock.take_shape(kinds[next_kind % kinds.size()], rock.at.y > 0.0)
		next_kind += 1
	place_rocky_coast()
	for rock in rocks:
		melt(rock)
	shore_stones.assign(shore_stones.filter(func(stone): return stone.perched > 0.0 or clear_of_rocks(stone.at, stone.radius - 4.0)))
	for rock in rocks:
		rock.turn = base_velocity(rock.at.x, rock.at.y).angle()
	for rock in flush_rocks:
		rock.turn = base_velocity(rock.at.x, rock.at.y).angle()
	for rock in rocks:
		if not rock.fixed:
			settle(rock)
	# Toda roca que toque un escalón lo cambia, según cuánto asome.
	for riser in slope.risers:
		for rock in rocks + flush_rocks:
			if riser.take(rock) and rock.flush:
				slope.holes.append(Hole.new(rock, riser))
		riser.open_mouths()
	for rock in flush_rocks:
		if rock.ledge <= 0.0:
			slope.holes.append(Hole.new(rock))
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
	measure_steps()
	ledge_faces = slope.build_faces(self)
	far_land = build_land(-1.0)
	near_land = build_land(1.0)
	surface_layer = Surface.new()
	surface_layer.bed = Surface.Pieces.cut(Bed.build(self))
	add_child(surface_layer)
	surface_layer.place_bases(self)
	place_rocks_on_screen()
	for part: Node2D in [aprons, front_aprons]:
		part.material = surface_layer.cushions.material
	for part: Node2D in [sheets, front_sheets]:
		part.material = surface_layer.slides.material
	sheets.draw.connect(draw_sheets.bind(sheets, back_rocks))
	front_sheets.draw.connect(draw_sheets.bind(front_sheets, front_rocks))
	aprons.draw.connect(draw_aprons.bind(aprons, back_rocks))
	craft.draw.connect(draw_craft)
	foreground.draw.connect(draw_foreground)
	front_aprons.draw.connect(draw_aprons.bind(front_aprons, front_rocks))
	# De abajo hacia arriba: rocas, almohada sobre su cara, kayak, la espuma que tapa el
	# casco y, por último, lo que está más cerca de la cámara que el kayak.
	for part: Node2D in [sheets, aprons, craft, surface_layer.spray, foreground, front_sheets, front_aprons]:
		add_child(part)
		# Godot calcula mal la caja de estas capas y, con la cámara cerca, no las dibujaba.
		RenderingServer.canvas_item_set_custom_rect(part.get_canvas_item(), true, Rect2(-1e5, -1e5, 2e5, 2e5))
	if not Engine.is_editor_hint():
		model = Model.new()
		add_child(model)
		swimmer_model = Model.new()
		swimmer_model.part = Model.BODY
		swimmer_model.render_target_update_mode = SubViewport.UPDATE_DISABLED
		add_child(swimmer_model)
		var meter := Meter.new()
		meter.view = self
		$"../HUD".add_child(meter)
		water = Field.new()
		water.configure(self, rocks, shelters)
		water.holes = slope.holes
		for rock in headlands:
			slope.trains.append(Wave.after(self, water, rock))
		for data: Array in WAVES:
			slope.trains.append(Wave.placed(self, water, data))
		surface_layer.refresh(self)
		Engine.time_scale = PACE
		show_navigation_title()


var headlands: Array[Rock] = []


func place_headlands() -> void:
	for data: Array in HEADLANDS:
		var side: int = data[1]
		var shape := PackedVector2Array()
		for p: Vector2 in data[2]:
			shape.append(Vector2(p.x, -side * p.y))
		var rock := Rock.new(Vector2(data[0], bank_y_at(data[0], FAR_EDGE if side < 0 else NEAR_EDGE)), 1.0)
		rock.set_outline(shape)
		rock.root(side)
		rocks.append(rock)
		headlands.append(rock)


const PASSAGE := 60.0 # Lo que queda libre entre una de ellas y una roca del medio.


func place_rocky_coast() -> void:
	var kinds := ["ancha", "cuña", "diagonal", "redonda"]
	for stretch: Array in ROCKY_COAST:
		var rng := RandomNumberGenerator.new()
		rng.seed = int(stretch[0])
		# Las sueltas de la orilla dejan su lugar.
		var stays := func(rock: Rock) -> bool:
			return rock.at.x < stretch[0] or rock.at.x > stretch[1] or absf(rock.at.y) < 100.0
		var middle := rocks.filter(func(rock): return stays.call(rock) and absf(rock.at.y) < 100.0)
		rocks.assign(rocks.filter(stays))
		var inland_stones: Array[Rock] = []
		for side: int in [-1, 1]:
			var edge: Array = FAR_EDGE if side < 0 else NEAR_EDGE
			var s: float = stretch[0]
			while s < stretch[1]:
				var size := lerpf(30.0, 54.0, sqrt(rng.randf()))
				s += size * rng.randf_range(0.75, 1.0)
				var kind: String = kinds[rng.randi() % kinds.size()]
				# Cuánto se mete: frente a una roca del medio, poco, para no cerrar el paso.
				var reach := size * rng.randf_range(0.8, 1.3)
				for rock in middle:
					if absf(rock.at.x - s) < rock.radius + size + 40.0:
						reach = minf(reach, absf(bank_y_at(s, edge)) - side * rock.at.y - side * (rock.shoulders.x if side < 0 else rock.shoulders.y) - PASSAGE)
				var rock := Rock.new(Vector2(s, 0), size, kind == "redonda")
				rock.take_shape(kind, side > 0)
				var bank := bank_y_at(s, edge)
				var tip := rock.shoulders.y if side < 0 else -rock.shoulders.x
				rock.at.y = bank - side * (reach - tip)
				rock.root(side, bank - rock.at.y)
				rock.fixed = true
				rocks.append(rock)
				if rng.randf() < 0.65:
					var small := lerpf(14.0, 34.0, rng.randf())
					var inland := Rock.new(Vector2(s + rng.randf_range(-30.0, 30.0), bank + side * (size * 0.6 + small + rng.randf_range(0.0, 30.0))), small, rng.randf() < 0.5)
					inland.take_shape(kinds[rng.randi() % kinds.size()], rng.randf() < 0.5)
					inland.perched = land_top(inland.at.x, side) - slope.level(inland.at.x, bank_y_at(inland.at.x, edge))
					inland.turn = rng.randf_range(-PI, PI)
					inland_stones.append(inland)
				s += size * rng.randf_range(0.75, 1.0) + (rng.randf_range(35.0, 80.0) if rng.randf() < 0.22 else 0.0)
		shore_stones.append_array(inland_stones)


# Toda roca de la orilla, del tamaño que sea, se funde con la costa: mitad en tierra y
# mitad en el agua. Es de la orilla si entre las dos no entra el kayak.
func melt(rock: Rock) -> void:
	if rock.rooted or rock.flush or rock.bypass_side != 0:
		return
	var side := -1 if absf(rock.at.y - bank_y_at(rock.at.x, FAR_EDGE)) < absf(rock.at.y - bank_y_at(rock.at.x, NEAR_EDGE)) else 1
	var bank := bank_y_at(rock.at.x, FAR_EDGE if side < 0 else NEAR_EDGE)
	var tip := rock.shoulders.y if side < 0 else -rock.shoulders.x
	var back := -rock.shoulders.x if side < 0 else rock.shoulders.y
	var away := side * (bank - rock.at.y)
	if away - back > HULL_CLEARANCE:
		return
	var reach := clampf(away + tip, rock.radius * 0.8, rock.radius * 1.3)
	rock.in_wall = rock.radius < (22.0 if side < 0 else 14.0) and bank_sight(rock.at.x, side) == 0.0
	rock.at.y = bank if rock.in_wall else bank - side * (reach - tip)
	rock.root(side, bank - rock.at.y)


# Las márgenes que siente el agua: donde hay una roca de costa, se acercan.
func open_banks(s: float, left: float, right: float) -> Vector2:
	var open := Vector2(left, right)
	for rock in headlands:
		var near := rock.pinch(s)
		if near <= 0.0:
			continue
		if rock.rooted < 0:
			open.x = maxf(open.x, lerpf(left, rock.at.y + rock.shoulders.y, near))
		else:
			open.y = minf(open.y, lerpf(right, rock.at.y + rock.shoulders.x, near))
	return open


# Rocas de prueba en la recta larga: una cara ancha de frente y otra en diagonal,
# para la almohada y el slide. El contorno es el que se ve, se choca y mueve el agua.
func place_test_rocks() -> void:
	for test_rock: Array in [
		[Vector2(2620, 15), [Vector2(-20, -56), Vector2(-24, 50), Vector2(-8, 60), Vector2(20, 34), Vector2(24, -30), Vector2(4, -60)]],
		[Vector2(3060, -10), [Vector2(-62, -26), Vector2(42, 40), Vector2(52, 28), Vector2(10, -26), Vector2(-48, -40)]],
	]:
		var rock := Rock.new(test_rock[0], 1.0)
		rock.set_outline(PackedVector2Array(test_rock[1]))
		rocks.append(rock)


# El resto de las rocas. Casi todas cerca de una costa y pocas adentro; más
# grandes que chicas, porque una grande arma un rápido y muchas chicas no. O están
# calzadas en la orilla o dejan lugar para que pase el kayak. La franja profunda
# queda libre: es la línea que conviene seguir. Las piedras de orilla son sólo
# dibujo; el casco no llega hasta ellas.
func scatter_rocks() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2412 # Repetir la misma bajada para comparar.
	var s := course.turns[0].from + 90.0
	while s < reach_length - 260:
		s += rng.randf_range(45, 150)
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		var radius := lerpf(14, 46, rng.randf())
		var bank := bank_y_at(s, FAR_EDGE if side < 0 else NEAR_EDGE)
		var band: Vector2 = Bed.deep_band(self, s, bank_y_at(s, FAR_EDGE), bank_y_at(s, NEAR_EDGE))
		var room := side * (bank - (band.x if side < 0 else band.y))
		var smooth := rng.randf() < 0.5
		var passage := HULL_CLEARANCE + radius + 18.0
		var away := radius * rng.randf_range(0.1, 0.6)
		if rng.randf() < 0.35 and passage < room - radius:
			away = lerpf(passage, room - radius, pow(rng.randf(), 2.0))
		var inside := shelters.kept_clear(s, side)
		var at := Vector2(s, bank - side * away)
		if inside or away + radius > room or not clear_of_rocks(at, radius + 60):
			continue
		rocks.append(Rock.new(at, radius, smooth))
	for side: float in [-1.0, 1.0]:
		s = 20.0
		while s < reach_length - 20:
			var radius := lerpf(4, 14, pow(rng.randf(), 1.5))
			var at := Vector2(s, bank_y_at(s, FAR_EDGE if side < 0 else NEAR_EDGE) - side * radius * rng.randf_range(0.3, 1.0))
			var hidden := side < 0 and bank_hidden(s)
			# Donde el canal pasa pegado a la costa caería como un poste.
			var steep: bool = Bed.depth_at(self, s, at.y - side * (radius + 6)) > Bed.DEPTH[1]
			if not hidden and not steep and clear_of_rocks(at, radius + 6):
				var stone := Rock.new(at, radius, rng.randf() < 0.6)
				stone.take_shape(["redonda", "ancha", "larga", "cuña"][rng.randi() % 4], rng.randf() < 0.5)
				stone.turn = rng.randf_range(-PI, PI)
				melt(stone)
				shore_stones.append(stone)
			s += rng.randf_range(10, 34) if rng.randf() < 0.6 else rng.randf_range(60, 150)
	shore_stones.sort_custom(func(a, b): return flat(river_point(a.at.x, a.at.y), 0).y < flat(river_point(b.at.x, b.at.y), 0).y)


# Si una barranca le da la espalda a la cámara, tapa lo que tiene detrás, en el agua:
# cuánta altura por cada unidad que se aleja de la orilla. 0, si no tapa nada.
func bank_sight(s: float, side: int) -> float:
	var inland := (river_point(s, side) - river_point(s, 0.0)).normalized()
	var across := flat(Vector2.RIGHT, 0)
	var down := flat(Vector2.DOWN, 0)
	# Hacia la cámara: la dirección del suelo que en pantalla baja derecho.
	var toward := Vector2(-down.x, across.x)
	if flat(toward, 0).y < 0.0:
		toward = -toward
	var facing := toward.dot(inland)
	return flat(toward, 0).y / -flat(Vector2.ZERO, 1.0).y / facing if facing > 0.001 else 0.0


# Donde la barranca lejana queda de espaldas a la cámara, tapa su orilla.
func bank_hidden(s: float) -> bool:
	var ahead := river_point(s + 8, bank_y_at(s + 8, FAR_EDGE)) - river_point(s, bank_y_at(s, FAR_EDGE))
	return flat(ahead.normalized(), 0).x < 0.1


# Largadas de prueba (G): los tres montones, las olas en agua abierta, la roca de costa, la costa rocosa, las dos rocas sumergidas, el escalón con muchas rocas,
# cara ancha y diagonal.
const TEST_RUNS := [Vector2(1130, 60), Vector2(1420, -60), Vector2(4230, -60), Vector2(4300, 0), Vector2(430, 20), Vector2(2400, 0), Vector2(5080, -56), Vector2(5500, 0), Vector2(5690, 0), Vector2(2430, 25), Vector2(2900, -10)]
var next_run := 0


func place_piles() -> void:
	for data: Array in Map.PILES:
		var rock := Rock.new(Vector2(data[0], bank_y_at(data[0], FAR_EDGE if data[1] < 0 else NEAR_EDGE)), data[2])
		rock.turn = base_velocity(rock.at.x, rock.at.y).angle()
		rock.pile_up(self, data[3], data[1], data[4])
		rocks.append(rock)


func place_sunken_rocks() -> void:
	for data: Array in SUNKEN_ROCKS:
		var rock := Rock.new(Vector2(data[0], data[1] * slope.half_width), data[2], data[5])
		rock.take_shape(data[4])
		rock.flush = true
		rock.cover = data[3]
		flush_rocks.append(rock)


func place_ledge_rocks() -> void:
	for data: Array in LEDGE_ROCKS:
		var riser = slope.risers[data[0]]
		var side: float = signf(data[1])
		var limit := absf(bank_y_at(riser.at, FAR_EDGE if side < 0 else NEAR_EDGE))
		var y: float = clampf(data[1] * slope.half_width, -limit, limit)
		var rock := Rock.new(Vector2(riser.at + riser.edge(y / slope.half_width), y), data[2], data[5])
		rock.take_shape(data[4], data[1] > 0.0)
		rock.fixed = true
		rock.flush = data[3]
		melt(rock)
		rock.at.x = riser.at + riser.edge(rock.at.y / slope.half_width)
		(flush_rocks if rock.flush else rocks).append(rock)


# Una piedra chica a caballo de dos terrazas parece calzada en un escalón: se
# corre lo mínimo hacia un costado para que su contorno quede sobre una sola.
func settle(rock: Rock) -> void:
	if rock.radius > 20.0 or resting_levels(rock, 0.0).size() == 1:
		return
	for shift in range(2, 31, 2):
		for side: float in [signf(rock.at.y), -signf(rock.at.y)]:
			var levels := resting_levels(rock, side * shift)
			# Tampoco a la franja profunda, que es la línea libre, ni a tierra.
			if levels.size() != 1 or levels.has(Bed.DEPTH[-1]) or levels.has(0.0):
				continue
			var moved := rock.at + Vector2(0, side * shift)
			var free := true
			for other in rocks:
				if other != rock and other.at.distance_to(moved) < minf(other.at.distance_to(rock.at), other.radius + rock.radius):
					free = false
			if free:
				rock.at = moved
				return


func resting_levels(rock: Rock, shift: float) -> Dictionary:
	var levels := {}
	for p in rock.outline:
		var spot := rock.at + Vector2(0, shift) + river_rate(rock.at, p.rotated(rock.turn))
		levels[Bed.depth_at(self, spot.x, spot.y)] = true
	return levels


func clear_of_rocks(at: Vector2, margin: float) -> bool:
	for rock in rocks + flush_rocks:
		if rock.at.distance_to(at) < rock.radius + margin:
			return false
	return true


func show_navigation_title() -> void:
	$"../HUD/Title".text = "Keep High — Laboratorio del río · Q caudal ×%.2f · G rocas de prueba · H escalones · E estudio del kayak · V volcar · Z cámara · T ritmo\n← → girar · ↑ remar · A D cantear (+ Espacio apoyo bajo, F alto)" % Field.DISCHARGE[discharge_index]


func river_rate(p: Vector2, v: Vector2) -> Vector2:
	return course.rate(p, v)


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	surface_layer.advance(self, delta)
	driver.command(self, hull)
	hull.advance(self, delta)
	model.advance(hull, delta)
	model.ride(self, hull, delta)
	var out: bool = hull.swimmer.active
	model.part = Model.BOAT if out else Model.ALL
	swimmer_model.render_target_update_mode = SubViewport.UPDATE_ALWAYS if out else SubViewport.UPDATE_DISABLED
	if out:
		swimmer_model.advance(hull.swimmer, delta)
		swimmer_model.ride(self, hull.swimmer, delta)
	follow()
	ease_camera(delta)
	queue_redraw()
	craft.queue_redraw()


# La cámara sigue al kayak, y el agua elige qué pedazos dibujar donde ella quedó.
func follow() -> void:
	# Las olas suben y bajan al kayak, no a la cámara.
	var at = who()
	camera.position = iso(boat_position(), -slope.wave(fposmod(at.downstream, reach_length), at.cross_stream)) + look_ahead
	surface_layer.look(self)


# Al salir del bote o volver a subir, la cámara pasa de uno a otro sin saltar.
func ease_camera(delta: float) -> void:
	var there := camera.position
	if followed != hull.swimmer.active:
		followed = hull.swimmer.active
		camera_gap = camera_last - there
		if camera_gap.length() > 500.0: # Volvió a otro lugar del río.
			camera_gap = Vector2.ZERO
	camera_last = there + camera_gap
	if camera_gap == Vector2.ZERO:
		return
	camera_gap *= exp(-delta / 0.35)
	if camera_gap.length() < 0.5:
		camera_gap = Vector2.ZERO
	camera.position = there + camera_gap
	surface_layer.look(self)


var camera_last := Vector2.ZERO


# A quién sigue la cámara: el casco o, si está nadando, el kayakista.
func who():
	return hull.swimmer if hull.swimmer.active else hull


func boat_position() -> Vector2:
	return who().position(self)


func draw_craft() -> void:
	if not model:
		return
	if hull.swimmer.active:
		swimmer_model.draw(self, hull.swimmer, craft)
	else:
		model.draw(self, hull, craft)


# El bote suelto puede estar a la vuelta de donde el río se repite.
func loose_boat() -> Vector2:
	return roundf((who().downstream - hull.downstream) / reach_length) * river_point(reach_length, 0)


func bend_angle(s: float) -> float:
	return course.angle(s)


func river_point(s: float, across: float) -> Vector2:
	return course.point(s, across)


## Corriente superficial sin efectos locales, en unidades de mundo/s (no de pantalla).
func base_velocity(along: float, _across: float) -> Vector2:
	return current_speed * course.tangent(along)


func kayak_water(p: Vector2) -> Vector2:
	return water.velocity(self, fposmod(p.x, reach_length), p.y)


func flow_at(along: float, across: float) -> float:
	return kayak_water(Vector2(along, across)).dot(base_velocity(along, across).normalized())


func bank_y_at(along: float, edge: Array) -> float:
	var start: Vector2 = edge[0]
	var x := start.x + fposmod(along - start.x, reach_length)
	for i in range(1, edge.size() + 1):
		var finish: Vector2 = edge[i % edge.size()]
		if i == edge.size():
			finish.x += reach_length
		if x <= finish.x:
			return lerpf(start.y, finish.y, inverse_lerp(start.x, finish.x, x))
		start = finish
	return start.y


# Altura de un punto respecto de donde `iso` dibuja otro.
func relief(from: Vector2, to: Vector2) -> float:
	return level_at(to) - level_at(from)


# Ejes horizontales a ±30°; el eje de altura apunta hacia arriba en pantalla.
# Los tres ejes tienen la misma escala proyectada.
# `flat` proyecta formas sueltas; `iso`, puntos del río, a la altura del agua que
# hay en ese lugar.
func flat(p: Vector2, height: float) -> Vector2:
	return Vector2((p.x - p.y) * cos(PI / 6), (p.x + p.y) * 0.5 - height)


func iso(p: Vector2, height: float) -> Vector2:
	return flat(p, height + level_at(p))


# Hasta esta distancia del eje puede haber algo apoyado en el agua.
const STEP_SIDE := 260.0


# El cauce siempre avanza en x: fuera de estas franjas alcanza con mirar x para
# saber si el escalón quedó antes o después.
func measure_steps() -> void:
	ledge_spans.clear()
	for riser in slope.risers:
		var from: float = riser.at - 12.0
		var to: float = riser.at + riser.arms * 2.0 + riser.run * 11.0 + 10.0
		for rock in riser.flush:
			from = minf(from, rock.at.x - rock.radius * 1.6)
			to = maxf(to, rock.at.x + rock.radius + riser.run * 11.0)
		var span := Vector2(INF, -INF)
		for i in 21:
			for side: float in [-STEP_SIDE, STEP_SIDE]:
				var x := river_point(lerpf(from, to, i / 20.0), side).x
				span = Vector2(minf(span.x, x), maxf(span.y, x))
		ledge_spans.append(span)


func level_at(p: Vector2) -> float:
	var lap := floorf(p.x / river_point(reach_length, 0).x)
	var here := p - lap * river_point(reach_length, 0) if lap != 0.0 else p
	var fallen := lap * slope.drop
	var s := INF # Buscar la sección cuesta: una vez para todos los escalones vecinos.
	var u := 0.0
	for i in ledge_spans.size():
		var riser = slope.risers[i]
		if here.x >= ledge_spans[i].y:
			fallen += riser.drop
		elif here.x > ledge_spans[i].x:
			if is_inf(s):
				s = section_near(here, riser.at)
				u = slope.side((here - river_point(s, 0)).dot(Vector2.from_angle(bend_angle(s) + PI / 2)))
			fallen += riser.fallen(s, u)
	for hole in slope.holes:
		if hole.riser:
			continue
		var gap := here - river_point(hole.rock.at.x, hole.rock.at.y)
		if gap.length() < hole.rock.radius * 2.5 + hole.length:
			s = section_near(here, hole.rock.at.x)
			fallen -= hole.swell(s, (here - river_point(s, 0)).dot(Vector2.from_angle(bend_angle(s) + PI / 2)))
	for train in slope.trains:
		var gap := here - river_point(train.start, train.middle(train.start))
		if gap.length() < train.finish - train.start + train.half * 2.0:
			s = section_near(here, train.start)
			fallen -= train.height(s, (here - river_point(s, 0)).dot(Vector2.from_angle(bend_angle(s) + PI / 2)))
	return -fallen


# Dónde queda, en el río, un punto corrido desde otro. A diferencia de `river_rate`,
# vale también lejos: una roca de costa abarca un tramo donde el cauce dobla.
func river_beside(at: Vector2, offset: Vector2) -> Vector2:
	var p := river_point(at.x, at.y) + offset
	var s := section_near(p, at.x)
	return Vector2(s, (p - river_point(s, 0)).dot(Vector2.from_angle(bend_angle(s) + PI / 2)))


# Sección del cauce cuya normal pasa por un punto.
func section_near(p: Vector2, s: float) -> float:
	for iteration in 16:
		var ahead := (p - river_point(s, 0)).dot(Vector2.from_angle(bend_angle(s)))
		s = clampf(s + clampf(ahead, -250.0, 250.0), 0.0, reach_length)
		if absf(ahead) < 0.02:
			break
	return s


func _draw() -> void:
	# Tramos idénticos a ambos lados: al envolver la posición no salta el paisaje.
	# El agua ya está debajo (surface_layer). Acá siguen los objetos emergidos.
	draw_reaches(ledge_faces)
	draw_reaches(far_land)
	# Las rocas que quedan más cerca de la cámara que el bote se dibujan después.
	front_rocks.clear()
	back_rocks.clear()
	near_rooted.clear()
	# Lo que ve la cámara donde está ahora: la pantalla recién la sigue en el cuadro
	# siguiente, y al saltar de lugar faltarían rocas.
	var size := get_viewport_rect().size / camera.zoom
	var screen := Rect2(camera.position - size * 0.5, size)
	var boat_drawn: bool = not hull.swimmer.active
	var boat_depth := flat(hull.position(self) + loose_boat(), 0).y
	for reach: int in [-1, 0, 1]:
		var origin := reach * river_point(reach_length, 0)
		var shift := iso(origin, 0)
		for i in drawn_rocks.size():
			var rock: Rock = drawn_rocks[i]
			# El bote suelto va entre las rocas, donde le toca por profundidad.
			if not boat_drawn and rock_depths[i] + flat(origin, 0).y > boat_depth:
				boat_drawn = true
				model.draw(self, hull, self, hull.swimmer.boat_seen(), loose_boat())
			var spot := rock_spots[i] + shift
			if not Engine.is_editor_hint() and not screen.grow(rock.radius * 3.0).has_point(spot):
				continue
			if rock.rooted > 0 or (rock.perched > 0.0 and rock.at.y > 0.0):
				near_rooted.append([rock, spot])
			elif hides_boat(rock, rock_depths[i], origin):
				front_rocks.append([rock, spot, shift])
			else:
				if rock.apron or rock.sheet:
					back_rocks.append([rock, spot, shift])
				rock.draw_body(self, spot)
	if not boat_drawn:
		model.draw(self, hull, self, hull.swimmer.boat_seen(), loose_boat())
	for part: Node2D in [sheets, aprons, foreground, front_sheets, front_aprons]:
		part.queue_redraw()


# Si una roca está más cerca de la cámara que el kayak. De lejos alcanza con comparar los
# centros; al lado de una cara larga no: cuenta de qué lado de esa cara está el bote.
func hides_boat(rock: Rock, depth: float, origin: Vector2) -> bool:
	var offset := boat_position() - origin - river_point(rock.at.x, rock.at.y)
	if offset.length() > rock.radius + 120.0:
		return depth > flat(boat_position() - origin, 0).y
	var away: Vector2 = rock.surface_from(offset.rotated(-rock.turn))[1]
	return away.rotated(rock.turn).dot(Vector2.ONE) < 0.0


var aprons := Node2D.new()
var front_aprons := Node2D.new()
var craft := Node2D.new()
var sheets := Node2D.new()
var front_sheets := Node2D.new()
var back_rocks := [] # Las que llevan almohada o slide sobre una cara que mira a la cámara.


func draw_aprons(on: Node2D, from: Array) -> void:
	for entry: Array in from:
		if entry[0].apron:
			on.draw_mesh(entry[0].apron, null, Transform2D(0.0, entry[2]))


func draw_sheets(on: Node2D, from: Array) -> void:
	for entry: Array in from:
		if entry[0].sheet:
			on.draw_mesh(entry[0].sheet, null, Transform2D(0.0, entry[2]))


# Lo que va por delante del kayak y de la espuma que lo tapa.
var foreground := Node2D.new()
var front_rocks := []
var near_rooted := [] # Clavadas en la margen cercana: van sobre la tierra.


func draw_foreground() -> void:
	for entry: Array in front_rocks:
		entry[0].draw_body(self, entry[1], foreground)
	draw_reaches(near_land, foreground)
	for entry: Array in near_rooted:
		entry[0].draw_body(self, entry[1], foreground)


# Dónde cae cada roca en pantalla. No se mueven: se calcula una sola vez.
var drawn_rocks: Array[Rock] = []
var rock_spots := PackedVector2Array()
var rock_depths := PackedFloat32Array()


func place_rocks_on_screen() -> void:
	drawn_rocks = shore_stones + rocks
	# De atrás hacia adelante: en una costa rocosa se tapan entre ellas.
	var depths := {}
	for rock in drawn_rocks:
		depths[rock] = flat(river_point(rock.at.x, rock.at.y), 0).y
	drawn_rocks.sort_custom(func(a, b): return depths[a] < depths[b])
	for rock in drawn_rocks:
		var center := river_point(rock.at.x, rock.at.y)
		rock_spots.append(iso(center, rock.perched))
		rock_depths.append(flat(center, 0).y)


func draw_reaches(mesh: ArrayMesh, on: Node2D = self) -> void:
	for reach in range(-1, 2):
		on.draw_mesh(mesh, null, Transform2D(0.0, iso(reach * river_point(reach_length, 0), 0)))


# A qué altura está la tierra junto a una margen.
func land_top(s: float, side: float) -> float:
	var low := slope.level(s, bank_y_at(minf(s, reach_length - 0.01), FAR_EDGE if side < 0.0 else NEAR_EDGE))
	if side > 0.0:
		return low + 10.0
	var even := 0.0
	for k in range(-4, 5):
		even += slope.level(s + k * 50.0) / 9.0
	return maxf(low + 12.0, even + 28.0)


# Tierra y barranca de una margen. La tierra baja más pareja que el agua: así el
# borde de arriba no copia cada escalón.
func build_land(side: float) -> ArrayMesh:
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	var edge: Array = FAR_EDGE if side < 0.0 else NEAR_EDGE
	var count := ceili(reach_length / 12.0)
	var rims := []
	for i in count + 1:
		var s := reach_length * i / count
		var at := river_point(s, bank_y_at(minf(s, reach_length - 0.01), edge))
		var low := slope.level(s, bank_y_at(minf(s, reach_length - 0.01), edge))
		var top := land_top(s, side)
		rims.append([at, low, top])
	var inland := flat(Vector2(0.0, side * 10000.0), 0.0)
	for walls: bool in [false, true]:
		for i in count:
			var a: Array = rims[i]
			var b: Array = rims[i + 1]
			var up_a := flat(a[0], a[2])
			var up_b := flat(b[0], b[2])
			if not walls:
				Slope.quad(points, colors, [up_a, up_b, up_b + inland, up_a + inland], Color("#526548") if side < 0.0 else Color("#627656"))
				continue
			# Sólo se ve la cara que mira a la cámara.
			var tangent: Vector2 = (b[0] - a[0]).normalized()
			if flat(tangent, 0).x * side >= -0.001:
				continue
			var earth := Color("#806b51")
			if side < 0.0:
				earth = earth.lerp(Color("#a68b69"), clampf(0.35 + tangent.y, 0, 1))
			Slope.quad(points, colors, [flat(a[0], a[1]), flat(b[0], b[1]), up_b, up_a], earth)
	return Slope.to_mesh(points, colors)
