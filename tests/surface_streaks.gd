extends SceneTree


func _initialize() -> void:
	call_deferred("check_surface")


func press(view, code: Key) -> void:
	var event := InputEventKey.new()
	event.pressed = true
	event.keycode = code
	view._unhandled_key_input(event)


func check_surface() -> void:
	var lab := preload("res://scenes/river_lab.tscn").instantiate()
	root.add_child(lab)
	var view = lab.get_node("RiverView")
	view.set_physics_process(false)
	var ok := true
	var dt := 1.0 / 60
	var bay := Vector2(1160, -174)
	ok = view.surface_step(bay, dt).x < bay.x and view.surface_step(Vector2(1160, 0), dt).x > 1160
	press(view, KEY_B)
	press(view, KEY_T)
	# Marcas ya presentes en el retorno (no boyas ni puntos inventados por el test).
	var upstream := false
	var downstream := false
	var probe = view.probe
	var before: PackedVector2Array = probe.buoys.duplicate()
	var center: float = view.bends.eddy.center.x
	view.streaks.advance(view, dt, center)
	for mark in view.streaks.marks:
		if not view.bends.eddy.contains(mark.source):
			continue
		var expected: Vector2 = probe.field.drift(view, mark.source, dt)
		ok = ok and mark.p.is_equal_approx(expected)
		upstream = upstream or mark.p.x < mark.source.x
		downstream = downstream or mark.p.x > mark.source.x
	ok = ok and upstream and downstream
	for tick in 360:
		view.streaks.advance(view, dt, center)
		for mark in view.streaks.marks:
			ok = ok and mark.tail.distance_to(mark.head) <= mark.length + 0.001
			ok = ok and mark.p.y >= view.bank_y_at(mark.p.x, view.FAR_EDGE) and mark.p.y <= view.bank_y_at(mark.p.x, view.NEAR_EDGE)
	ok = ok and probe.buoys == before
	press(view, KEY_V)
	var p: Vector2 = view.bends.eddy.point_at(Vector2(0, -0.65))
	ok = ok and view.surface_step(p, dt).is_equal_approx(probe.field.drift(view, p, dt, true)) and view.surface_step(p, dt).x > p.x
	if not ok:
		push_error("Los trazos no respetan la deriva, el cauce o la longitud visual.")
	quit(0 if ok else 1)
