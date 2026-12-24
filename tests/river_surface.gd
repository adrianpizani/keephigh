extends SceneTree

# La piel del agua tiene que mostrar la misma corriente que mueve al bote.


func _initialize() -> void:
	call_deferred("check_surface")


func press(view, code: Key) -> void:
	var event := InputEventKey.new()
	event.pressed = true
	event.keycode = code
	view._unhandled_key_input(event)


func matches(view, water: Callable) -> bool:
	var layer = view.surface_layer
	var arrays: Array = layer.skin.surface_get_arrays(0)
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var ground: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var sections := ceili(view.REACH_LENGTH / layer.STEP)
	var worst := 0.0
	for i in range(1, sections, 7):
		for row in range(1, layer.ROWS - 1, 5):
			var k: int = i * layer.ROWS + row
			var s: float = view.REACH_LENGTH * i / sections
			var y := lerpf(view.bank_y_at(s, view.FAR_EDGE), view.bank_y_at(s, view.NEAR_EDGE), row / float(layer.ROWS - 1))
			if ground[k].distance_to(view.river_point(s, y)) > 0.1:
				return false
			var shown: Vector2 = (Vector2(colors[k].r, colors[k].g) * 2.0 - Vector2.ONE) * layer.TOP_SPEED
			worst = maxf(worst, shown.distance_to(water.call(s, y) / layer.discharge(view)))
	print("Mayor diferencia entre lo dibujado y la corriente: ", worst)
	return worst < 1.5


# Cada reparo tiene que tener su borde marcado donde el agua cambia.
func edges_marked(view) -> bool:
	var layer = view.surface_layer
	var ok := true
	for rock in view.rocks:
		for side: float in [-1.0, 1.0]:
			var line: Vector4 = layer.eddyline(view, view.water, rock.wake_point(0.4, side))
			ok = ok and absf(line.x) < 0.01 and line.y > 0.0
		# El borde nace en los hombros: lo más ancho de la roca, a los costados.
		for side: float in [-1.0, 1.0]:
			var birth: Vector2 = rock.wake_point(0, side) - rock.at
			for p: Vector2 in rock.outline:
				ok = ok and side * birth.y >= side * p.y - 0.001
			ok = ok and birth.x < rock.radius * 0.5
	# Con otra silueta, la estela sigue sus propios hombros.
	var odd = view.Rock.new(Vector2(500, 10), 20, false, 1)
	odd.set_outline(PackedVector2Array([Vector2(22, -4), Vector2(6, 25), Vector2(-18, 9), Vector2(2, -13)]))
	ok = ok and odd.wake_point(0, 1).is_equal_approx(Vector2(504, 35)) and odd.wake_point(0, -1).is_equal_approx(Vector2(504, -3))
	var eddy = view.bends.eddy
	var canal: Vector4 = layer.eddyline(view, view.water, eddy.point_at(Vector2(0, 1.15)))
	ok = ok and absf(canal.x) < 0.01 and canal.y > 0.9
	ok = ok and view.bay_shelter(Vector2(1160, -145)) > 0.4 and view.bay_shelter(Vector2(1160, -145)) < 0.6
	ok = ok and layer.eddyline(view, view.water, Vector2(1160, -145)).y > 0.9
	# En la recta larga, lejos de rocas, no hay ningún borde.
	return ok and layer.eddyline(view, view.water, Vector2(2540, 0)).y == 0.0


# La transparencia separa o junta los tonos del fondo, sin tocar la profundidad.
func clarity_only_paints(view) -> bool:
	var depth: float = view.Bed.depth_at(view, 1160, 0)
	var contrast := []
	for clarity: float in [0.0, 0.4, 1.0]:
		view.water_clarity = clarity
		var shallow: Color = view.Bed.tone(1, clarity)
		contrast.append(shallow.get_luminance() - view.Bed.tone(3, clarity).get_luminance())
	view.water_clarity = 1.0
	return (is_zero_approx(contrast[0]) and contrast[0] < contrast[1] and contrast[1] < contrast[2]
		and view.Bed.depth_at(view, 1160, 0) == depth)


func check_surface() -> void:
	var lab := preload("res://scenes/river_lab.tscn").instantiate()
	root.add_child(lab)
	var view = lab.get_node("RiverView")
	view.set_physics_process(false)
	var ok := matches(view, func(s, y): return view.kayak_water(Vector2(s, y)))
	ok = edges_marked(view) and ok
	ok = clarity_only_paints(view) and ok
	# El caudal acelera el reloj, sin rehacer la malla.
	var skin = view.surface_layer.skin
	press(view, KEY_Q)
	ok = ok and view.surface_layer.skin == skin and is_equal_approx(view.surface_layer.discharge(view), 1.35)
	ok = matches(view, func(s, y): return view.kayak_water(Vector2(s, y))) and ok
	# Cada modo del ensayo muestra su propia agua.
	press(view, KEY_B)
	press(view, KEY_V)
	ok = matches(view, func(s, y): return view.base_velocity(s, y)) and ok
	press(view, KEY_B)
	ok = matches(view, func(s, y): return view.kayak_water(Vector2(s, y))) and ok
	if not ok:
		push_error("La superficie no muestra la corriente que mueve al bote.")
	quit(0 if ok else 1)
