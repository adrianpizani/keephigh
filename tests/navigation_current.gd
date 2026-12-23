extends SceneTree


func _initialize() -> void:
	call_deferred("check_navigation")


func press(view, code: Key) -> void:
	var event := InputEventKey.new()
	event.pressed = true
	event.keycode = code
	view._unhandled_key_input(event)


func check_navigation() -> void:
	var lab := preload("res://scenes/river_lab.tscn").instantiate()
	root.add_child(lab)
	var view = lab.get_node("RiverView")
	view.set_physics_process(false)
	var rock = view.boulder
	var dt := 1.0 / 60
	press(view, KEY_T)
	var start := Vector2(view.downstream, view.cross_stream)
	press(view, KEY_B)
	press(view, KEY_T)
	var floats = view.probe
	var ok: bool = floats.field == view.water and floats.buoys[1] == start
	press(view, KEY_B)
	var reference = view.Field.new()
	reference.configure(view, [])
	var control := start
	var sideways := 0.0
	var max_gap := 0.0
	# Hasta dos radios desde el centro. Medir también la distancia real al
	# casco: el desvío que se compara no puede venir de una colisión.
	var rock_center: Vector2 = view.river_point(rock.at.x, rock.at.y)
	var bow_clear := true
	while bow_clear and view.downstream < rock.at.x and floats.elapsed < 10:
		var bow: Vector2 = view.hull.end_world(view, view.hull.BOW)
		var stern: Vector2 = view.hull.end_world(view, -view.hull.STERN)
		bow_clear = bow.distance_to(rock_center) > rock.radius + view.hull.TIP_RADIUS + 6.0 \
			and stern.distance_to(rock_center) > rock.radius + view.hull.TIP_RADIUS + 6.0
		if not bow_clear:
			break
		control = reference.drift(view, control, dt)
		floats.advance(view, dt)
		view._physics_process(dt)
		var kayak := Vector2(view.downstream, view.cross_stream)
		ok = ok and view.boat_position().distance_to(rock_center) > rock.radius + 37
		max_gap = maxf(max_gap, kayak.distance_to(floats.buoys[1]))
		sideways = maxf(sideways, kayak.y - control.y)
	ok = ok and floats.elapsed < 10 and max_gap < 0.02 and sideways > 2.0
	print("Antes del contacto: desvío lateral respecto al control %.2f; separación kayak–boya %.4f" % [sideways, max_gap])
	for tick in 450:
		view._physics_process(dt)
		ok = ok and rock.separation(view.river_point(rock.at.x, rock.at.y), view.boat_position(), view.heading).length() < 0.01
	ok = ok and view.downstream > rock.at.x
	# Los ensayos pueden quitar elementos; nunca reconfiguran el mapa real.
	# Detrás del bloque: estela con retorno, no una órbita circular.
	var p: Vector2 = rock.wake_point(0.35, 0)
	var v: Vector2 = view.kayak_water(p)
	ok = ok and rock.shelter(p) > 0.5 and v.x < 0
	press(view, KEY_B)
	press(view, KEY_C)
	press(view, KEY_C)
	ok = ok and view.probe.field != view.water and view.probe.velocity(view, p).x > 0
	press(view, KEY_Q)
	press(view, KEY_V)
	press(view, KEY_B)
	ok = ok and view.kayak_water(p).is_equal_approx(v * 1.35)
	press(view, KEY_Q)
	ok = ok and view.kayak_water(p).is_equal_approx(v * 0.75)
	# La regla no busca el punto (1540, 0): otra roca puede desviar la
	# vena por el lateral opuesto, sin cambiar el código del campo.
	var other = view.Rock.new(Vector2(1480, -4), 22, false, -1)
	var alternate = view.Field.new()
	alternate.configure(view, [other])
	var incoming: Vector2 = alternate.velocity(view, other.at.x - 35, other.at.y)
	ok = ok and incoming.y < 0 and incoming.angle_to(reference.velocity(view, other.at.x - 35, other.at.y)) > 0.15
	if not ok:
		push_error("La navegación no comparte la deriva libre, el desvío previo o el caudal.")
	quit(0 if ok else 1)
