extends SceneTree


func _initialize() -> void:
	call_deferred("check_probe")


func key(view, code: Key) -> void:
	var event := InputEventKey.new()
	event.pressed = true
	event.keycode = code
	view._unhandled_key_input(event)


func select_case(view, kind: int) -> void:
	for i in view.Probe.LABELS.size():
		if view.probe.kind == kind:
			return
		key(view, KEY_C)


func full_run(view) -> bool:
	var probe = view.probe
	var last: PackedVector2Array = probe.buoys.duplicate()
	var settled := Vector2.ZERO
	for tick in 6500:
		probe.advance(view, 1.0 / 30)
		for i in 3:
			var p: Vector2 = probe.buoys[i]
			if p.x < last[i].x or p.y < view.bank_y_at(p.x, view.FAR_EDGE) or p.y > view.bank_y_at(p.x, view.NEAR_EDGE):
				push_error("Boya fuera de cauce o sin avance en %s" % p)
				return false
			last[i] = p
		if tick == 4500:
			settled = probe.buoys[0]
		if probe.finished:
			return probe.uniform and is_equal_approx(probe.buoys[0].x, view.REACH_LENGTH) and Array(probe.arrivals).min() > 0
	# En la suelta angular la amarilla llega desde agua abierta hasta la
	# terraza y ahí casi se para. No alcanza con que simplemente no llegue.
	var p: Vector2 = probe.buoys[0]
	return (not probe.uniform and p.x > probe.start + 10 and p.y - view.bank_y_at(p.x, view.FAR_EDGE) < 7
		and settled.distance_to(p) < 2 and probe.reading(view, 0) == "casi quieta"
		and probe.arrivals[0] < 0 and probe.arrivals[1] > 0 and probe.arrivals[2] > 0)


func coastal_eddy(view, field) -> bool:
	var eddy = field.bends.eddy
	# La huella recorre casi todo el arco con una banda de agua entre ella
	# y la costa, inclusive donde más se acercan.
	if eddy.axes.x * 2.0 < view.ARC * 0.85 or eddy.axes.x < 5.0 * eddy.axes.y:
		return false
	for i in 64:
		var rim: Vector2 = eddy.point_at(Vector2.from_angle(TAU * i / 64.0))
		if rim.y - view.bank_y_at(rim.x, view.FAR_EDGE) < 16:
			return false
	for side: int in [-1, 1]:
		var p: Vector2 = eddy.point_at(Vector2(0, 0.65 * side))
		var v: Vector2 = field.velocity(view, p.x, p.y)
		if v.dot(view.base_velocity(p.x, p.y)) * side <= 0 or v.length() > view.current_speed * 0.25:
			return false
	return true


func quiet_vs_exposed_bank(view, field) -> bool:
	# Misma distancia a tierra, en ambas orientaciones de curva. El buffer no
	# es parte del eddy; la terraza somera sola puede retener un objeto.
	for bend: float in [view.BEND_START, view.RIGHT_START]:
		var s: float = bend + 0.55 * view.ARC
		var left: float = view.bank_y_at(s, view.FAR_EDGE) + 2.0
		var right: float = view.bank_y_at(s, view.NEAR_EDGE) - 2.0
		var quiet := Vector2(s, left if bend == view.BEND_START else right)
		var exposed := Vector2(s, right if bend == view.BEND_START else left)
		var p := quiet
		for i in 900:
			p = field.drift(view, p, 1.0 / 30)
		if field.in_return(quiet) or quiet.distance_to(p) > 0.5 or field.velocity(view, exposed.x, exposed.y).length() < 10:
			return false
	return true


func spine_inside(view, field) -> bool:
	for i in range(field.sections.size() - 1):
		var a: Vector2 = field.vertices[i]
		var segment: Vector2 = field.vertices[i + 1] - a
		for j in 40:
			var s := lerpf(field.sections[i], field.sections[i + 1], j / 40.0)
			var left: Vector2 = view.river_point(s, view.bank_y_at(s, view.FAR_EDGE))
			var right: Vector2 = view.river_point(s, view.bank_y_at(s, view.NEAR_EDGE))
			var fraction := (a - left).cross(segment) / (right - left).cross(segment)
			if not (fraction >= 0 and fraction <= 1):
				push_error("La vena cruza tierra en la sección %.1f" % s)
				return false
	return true


func check_probe() -> void:
	var lab := preload("res://scenes/river_lab.tscn").instantiate()
	root.add_child(lab)
	var view = lab.get_node("RiverView")
	view.set_physics_process(false)
	view._physics_process(0.1)
	var boat: Vector2 = view.boat_position()
	key(view, KEY_B)
	var ok: bool = view.probe.full_river and view.probe.start == 0 and is_equal_approx(view.probe.gate, view.REACH_LENGTH)
	ok = ok and view.probe.field == view.water and view.water.eddies.has(view.bends.eddy)
	ok = ok and spine_inside(view, view.water)
	for tick in 6500:
		view.probe.advance(view, 1.0 / 30)
		if tick % 20 == 0:
			for p: Vector2 in view.probe.buoys:
				ok = ok and p.y >= view.bank_y_at(p.x, view.FAR_EDGE) and p.y <= view.bank_y_at(p.x, view.NEAR_EDGE)
				for rock in view.rocks:
					if absf(rock.at.x - p.x) < 100:
						ok = ok and rock.contact(view.river_point(p.x, p.y) - view.river_point(rock.at.x, rock.at.y))[0] >= 4.98
	print("Río navegable ×1, posiciones y lecturas: ", view.probe.buoys, " ", [view.probe.reading(view, 0), view.probe.reading(view, 1), view.probe.reading(view, 2)])
	ok = ok and view.probe.reading(view, 0) == "casi quieta"
	key(view, KEY_T)
	for tick in 2700:
		view.probe.advance(view, 1.0 / 30)
	print("Suelta corta del mapa, llegadas y permanencias: ", view.probe.arrivals, " ", view.probe.residence)
	# La amarilla remonta en el bajo interior; blanca y rosa pasan. La estela
	# del bloque ya no es un remolino que retenga la boya central.
	ok = ok and view.probe.residence[0] > 30 and view.probe.arrivals[0] < 0
	ok = ok and view.probe.arrivals[1] > 0 and view.probe.arrivals[2] > 0
	key(view, KEY_T)
	# Mantener las comparaciones de caudal sobre la referencia sin reparos.
	select_case(view, view.Probe.Case.REFERENCE)
	ok = ok and view.probe.field != view.water and view.probe.field.eddies.is_empty()
	ok = ok and spine_inside(view, view.probe.field)
	for run in 3:
		ok = full_run(view) and ok
		print("Vuelta completa ×", view.Field.DISCHARGE[view.discharge_index], ": ", view.probe.arrivals)
		key(view, KEY_Q)
	key(view, KEY_V)
	ok = full_run(view) and ok
	key(view, KEY_V)
	key(view, KEY_T)
	var starts: PackedVector2Array = view.probe.buoys.duplicate()
	var field = view.probe.field
	var s: float = starts[1].x
	var deep: Vector2 = view.Bed.deep_band(view, s, view.bank_y_at(s, view.FAR_EDGE), view.bank_y_at(s, view.NEAR_EDGE))
	var center_y := (deep.x + deep.y) * 0.5
	var fast: Vector2 = field.velocity(view, s, center_y)
	var slow: Vector2 = field.velocity(view, s, view.bank_y_at(s, view.FAR_EDGE) + 2)
	var impact: float = field.sections[field.impacts[0]]
	# La vena dobla en el impacto, pero repartida: nunca en un solo paso.
	var inbound: Vector2 = field.velocity(view, impact - field.TURN_BLEND, 0)
	var outbound: Vector2 = field.velocity(view, impact + field.TURN_BLEND, 0)
	ok = ok and fast.length() > slow.length() and absf(inbound.angle_to(outbound)) > 0.3
	for i in 2000:
		view._physics_process(1.0 / 60)
		for p: Vector2 in view.probe.buoys:
			ok = ok and p.y >= view.bank_y_at(p.x, view.FAR_EDGE) and p.y <= view.bank_y_at(p.x, view.NEAR_EDGE)
	var angular_times: PackedFloat32Array = view.probe.arrivals.duplicate()
	view.queue_redraw()
	await process_frame
	ok = ok and view.probe.finished and absf(view.probe.buoys[1].y - center_y) > 5
	key(view, KEY_Q)
	ok = ok and view.probe.buoys == starts and is_equal_approx(field.velocity(view, s, center_y).length(), fast.length() * 1.35)
	for i in 2000:
		view._physics_process(1.0 / 60)
	for i in 3:
		ok = ok and view.probe.arrivals[i] > 0 and view.probe.arrivals[i] < angular_times[i]
	key(view, KEY_V)
	for i in 120:
		view._physics_process(1.0 / 60)
	ok = ok and view.probe.buoys[0].x == view.probe.buoys[2].x and view.probe.buoys[1].x > starts[1].x
	for i in 1500:
		view._physics_process(1.0 / 60)
	var times: PackedFloat32Array = view.probe.arrivals
	ok = ok and view.probe.finished and times[0] < times[1] and times[1] < times[2]
	ok = ok and boat.is_equal_approx(view.boat_position())
	key(view, KEY_R)
	ok = ok and view.probe.buoys == starts and not view.probe.finished
	key(view, KEY_V)
	while view.discharge_index != 0:
		key(view, KEY_Q)
	var q: int = view.discharge_index
	var ref: Vector2 = field.velocity(view, 1595, 65)
	var probe = view.probe
	var control_vertices: PackedVector2Array = field.vertices.duplicate()
	for variant in [probe.Case.INNER_BEND, probe.Case.BOULDER]:
		select_case(view, variant)
		ok = ok and probe.kind == variant and view.probe.buoys == starts and q == view.discharge_index
		if variant == probe.Case.BOULDER:
			ok = ok and absf(ref.angle_to(field.velocity(view, 1595, 65))) > 0.1
		else:
			ok = ok and field.vertices == control_vertices and ref.is_equal_approx(field.velocity(view, 1595, 65))
			ok = coastal_eddy(view, field) and quiet_vs_exposed_bank(view, field) and ok
			for bend: float in [view.BEND_START, view.RIGHT_START]:
				var section: float = bend + view.ARC * 0.55
				var left: float = view.bank_y_at(section, view.FAR_EDGE)
				var right: float = view.bank_y_at(section, view.NEAR_EDGE)
				var inner := left + 10 if bend == view.BEND_START else right - 10
				var outer := right - 10 if bend == view.BEND_START else left + 10
				var inner_speed: float = field.velocity(view, section, inner).length()
				ok = ok and inner_speed > 0 and inner_speed < field.velocity(view, section, outer).length() * 0.5
				if bend == view.RIGHT_START:
					ok = ok and not field.in_return(Vector2(section, inner))
					ok = ok and field.drift(view, Vector2(section, inner), 0.1).x > section
		ok = ok and spine_inside(view, field)
		view.queue_redraw()
		await process_frame
		key(view, KEY_1)
		ok = ok and view.probe.followed == 0
		var remounted := false
		var passive: Vector2 = starts[0]
		for i in 5400:
			var last: PackedVector2Array = view.probe.buoys.duplicate()
			view.probe.advance(view, 1.0 / 60)
			if variant == probe.Case.INNER_BEND:
				passive = field.drift(view, passive, 1.0 / 60)
				ok = ok and passive.is_equal_approx(view.probe.buoys[0])
			for j in 3:
				var pos: Vector2 = view.probe.buoys[j]
				remounted = remounted or (pos.x < last[j].x and view.probe.residence[j] > 3)
				if variant == probe.Case.BOULDER:
					ok = ok and view.boulder.contact(view.river_point(pos.x, pos.y) - view.river_point(view.boulder.at.x, view.boulder.at.y))[0] >= 4.98
		print(probe.LABELS[variant], " llegadas: ", view.probe.arrivals, " permanencia: ", view.probe.residence)
		ok = ok and Array(view.probe.arrivals).max() > 0
		if variant == probe.Case.BOULDER:
			# Estela con retorno local, no una órbita que retenga boyas.
			var wake: Vector2 = view.boulder.wake_point(0.3, 0)
			ok = ok and view.boulder.shelter(wake) > 0.5
			ok = ok and field.velocity(view, wake.x, wake.y).x < 0
			ok = ok and Array(view.probe.arrivals).min() > 0
		else:
			ok = ok and remounted and view.probe.residence[0] > 30 and view.probe.arrivals[0] < 0
			ok = ok and view.probe.arrivals[1] > 0 and is_equal_approx(view.probe.arrivals[2], angular_times[2])
		key(view, KEY_R)
		ok = ok and Array(view.probe.residence).max() == 0 and Array(view.probe.arrivals).max() < 0
	key(view, KEY_C)
	ok = ok and probe.kind == probe.Case.REFERENCE
	key(view, KEY_B)
	ok = ok and view.probe == null and boat.is_equal_approx(view.boat_position())
	if not ok:
		push_error("La suelta, llegada, repetición o vuelta al kayak no cumple la referencia.")
	else:
		print("Izquierda / centro / derecha (s). Angular ×1: ", angular_times, "; uniforme: ", times)
	quit(0 if ok else 1)
