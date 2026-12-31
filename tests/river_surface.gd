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
	# Los triángulos que se dibujan, en orden, juntando los pedazos.
	var colors := PackedColorArray()
	var ground := PackedVector2Array()
	for piece: Array in layer.skin:
		var arrays: Array = piece[0].surface_get_arrays(0)
		for corner: int in arrays[Mesh.ARRAY_INDEX]:
			colors.append(arrays[Mesh.ARRAY_COLOR][corner])
			ground.append(arrays[Mesh.ARRAY_TEX_UV][corner])
	# Las secciones parejas y las que marcan los escalones, como en la malla.
	var count := ceili(view.reach_length / layer.STEP)
	var sections: Array = view.slope.breaks()
	for i in count + 1:
		sections.append(view.reach_length * i / count)
	sections.sort()
	if ground.size() < (sections.size() - 1) * (layer.ROWS - 1) * 6:
		return false
	var worst := 0.0
	for i in range(1, sections.size() - 1, 7):
		for row in range(1, layer.ROWS - 1, 5):
			# Cada cuadradito son seis esquinas; la tercera es la suya.
			var k: int = ((i - 1) * (layer.ROWS - 1) + row - 1) * 6 + 2
			var s: float = sections[i]
			var y := lerpf(view.bank_y_at(s, view.FAR_EDGE), view.bank_y_at(s, view.NEAR_EDGE), row / float(layer.ROWS - 1))
			s = view.slope.warp(s, y)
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
			if side == rock.rooted:
				continue # De ese lado la roca sigue tierra adentro.
			var birth: Vector2 = rock.wake_point(0, side) - rock.at
			for p: Vector2 in rock.outline:
				ok = ok and side * birth.y >= side * p.y - 0.001
			ok = ok and birth.x < rock.radius * 0.5
	# Con otra silueta, la estela sigue sus propios hombros.
	var odd = view.Rock.new(Vector2(500, 10), 20, false, 1)
	odd.set_outline(PackedVector2Array([Vector2(22, -4), Vector2(6, 25), Vector2(-18, 9), Vector2(2, -13)]))
	ok = ok and odd.wake_point(0, 1).is_equal_approx(Vector2(504, 35)) and odd.wake_point(0, -1).is_equal_approx(Vector2(504, -3))
	var eddy = view.shelters.eddies[0]
	var canal: Vector4 = layer.eddyline(view, view.water, eddy.point_at(Vector2(0, 1.15)))
	ok = ok and absf(canal.x) < 0.01 and canal.y > 0.9
	ok = ok and view.shelters.bay(Vector2(1160, -145)).x > 0.4 and view.shelters.bay(Vector2(1160, -145)).x < 0.6
	ok = ok and layer.eddyline(view, view.water, Vector2(1160, -145)).y > 0.9
	# Antes de la costa rocosa, lejos de rocas, no hay ningún borde.
	return ok and layer.eddyline(view, view.water, Vector2(2450, 0)).y == 0.0


# Lo hundido de las rocas se ve a través del agua, salvo que sea opaca.
func sunken_rocks_show(view) -> bool:
	var shown: bool = not view.surface_layer.bases.is_empty()
	view.water_clarity = 0.0
	var hidden: bool = view.surface_layer.bases.is_empty()
	view.water_clarity = 1.0
	return shown and hidden and not view.surface_layer.bases.is_empty()


# Una roca hace almohada si recibe el agua de frente y slide si la parte; nunca las dos.
func pillows_and_slides(view) -> bool:
	var ok := true
	var count := Vector2i.ZERO
	for rock in view.rocks:
		count += Vector2i(int(rock.pillow > 0.0), int(rock.slick > 0.0))
		ok = ok and not (rock.pillow > 0.0 and rock.slick > 0.0)
	print("Rocas con almohada: %d; con slide: %d" % [count.x, count.y])
	return ok and count.x > 0 and count.y > 0


func check_surface() -> void:
	var lab := preload("res://scenes/river_lab.tscn").instantiate()
	root.add_child(lab)
	var view = lab.get_node("RiverView")
	view.set_physics_process(false)
	var ok := matches(view, func(s, y): return view.kayak_water(Vector2(s, y)))
	ok = edges_marked(view) and ok
	ok = sunken_rocks_show(view) and ok
	ok = pillows_and_slides(view) and ok
	# El caudal acelera el reloj, sin rehacer la malla.
	var skin = view.surface_layer.skin
	press(view, KEY_Q)
	ok = ok and view.surface_layer.skin == skin and is_equal_approx(view.surface_layer.discharge(view), 1.35)
	ok = matches(view, func(s, y): return view.kayak_water(Vector2(s, y))) and ok
	if not ok:
		push_error("La superficie no muestra la corriente que mueve al bote.")
	quit(0 if ok else 1)
