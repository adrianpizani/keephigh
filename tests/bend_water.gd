extends SceneTree


func _initialize() -> void:
	call_deferred("check_bends")


func check_bends() -> void:
	var lab := preload("res://scenes/river_lab.tscn").instantiate()
	root.add_child(lab)
	var view = lab.get_node("RiverView")
	view.set_physics_process(false)
	var probe = view.Probe.new()
	probe.release(view)
	var eddy = view.bends.eddy
	var dt := 1.0 / 30
	# Entrar a la curva desde aguas arriba, no colocar el bote en el eddy.
	view.downstream = view.BEND_START - 75
	view.cross_stream = view.bank_y(view.FAR_EDGE) + 92
	var start := Vector2(view.downstream, view.cross_stream)
	var ok: bool = not eddy.contains(start)
	var residence := 0.0
	var upstream := 0.0
	for tick in 3000:
		var before: float = view.downstream
		view._physics_process(dt)
		if eddy.contains(Vector2(view.downstream, view.cross_stream)):
			residence += dt
			upstream += maxf(0, before - view.downstream)
		else:
			residence = 0.0
	print("Kayak sin remar: %.1f s continuos en el reparo, %.1f unidades remontadas" % [residence, upstream])
	ok = ok and residence > 50
	# La entrada a la deriva ya no depende de que el casco siga de frente y roce una roca.
	# En la franja que remonta, el casco sin remar sigue retrocediendo.
	# Lejos de la roca de s = 2306, que desvía el agua lenta que tiene cerca.
	view.downstream = 2180.0
	view.cross_stream = view.bank_y(view.FAR_EDGE) + 64.0
	view.heading = PI / 2
	view.paddle_velocity = Vector2.ZERO
	var held := 0.0
	var returned := 0.0
	for tick in 90:
		var before: float = view.downstream
		view._physics_process(dt)
		if eddy.contains(Vector2(view.downstream, view.cross_stream)):
			held += dt
			returned += maxf(0.0, before - view.downstream)
	ok = ok and held > 2.0 and returned > 4.0
	# Sin bloqueo del casco: apuntar hacia el canal y remar fuera.
	view.heading = view.bend_angle(view.downstream) + PI / 2
	Input.action_press("ui_up")
	for tick in 100:
		view._physics_process(dt)
	Input.action_release("ui_up")
	ok = ok and not eddy.contains(Vector2(view.downstream, view.cross_stream))
	ok = ok and view.flow_at(view.downstream, view.cross_stream) > view.current_speed * 0.7

	# Sobre el segundo bajo, lejos del límite de casco: mucho más lento
	# pero hacia abajo. En el canal y en un bajo no elegido sigue corriendo.
	var s: float = view.RIGHT_START + 0.5 * view.ARC
	var quiet := Vector2(s, view.bank_y_at(s, view.NEAR_EDGE) - 60)
	var exposed_s: float = view.RIGHT_START + view.ARC + view.EXIT_RUN + 0.55 * view.ARC
	var exposed := Vector2(exposed_s, view.bank_y_at(exposed_s, view.FAR_EDGE) + 60)
	ok = ok and view.Bed.depth_at(view, quiet.x, quiet.y) == view.Bed.depth_at(view, exposed.x, exposed.y)
	for kayak: bool in [true, false]:
		var v: Vector2 = view.kayak_water(quiet) if kayak else probe.field.velocity(view, quiet.x, quiet.y)
		var main: Vector2 = view.kayak_water(Vector2(s, 0)) if kayak else probe.field.velocity(view, s, 0)
		var open: Vector2 = view.kayak_water(exposed) if kayak else probe.field.velocity(view, exposed.x, exposed.y)
		ok = ok and v.dot(view.base_velocity(s, quiet.y)) > 0 and v.length() < main.length() * 0.10
		ok = ok and open.length() > view.current_speed * 0.5
	print("Segundo bajo a ×1: %.2f unidades/s" % view.kayak_water(quiet).length())
	view.downstream = quiet.x
	view.cross_stream = quiet.y
	view.paddle_velocity = Vector2.ZERO
	var passive := quiet
	for tick in 300:
		view._physics_process(dt)
		passive = probe.field.drift(view, passive, dt)
	ok = ok and view.downstream > s and passive.x > s
	ok = ok and passive.distance_to(Vector2(view.downstream, view.cross_stream)) < 1.0
	if not ok:
		push_error("No se distinguen retención, salida remando, bajo lento y bajo expuesto.")
	quit(0 if ok else 1)
