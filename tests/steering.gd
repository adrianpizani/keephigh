extends SceneTree


func _initialize() -> void:
	call_deferred("check_steering")


func check_steering() -> void:
	var lab := preload("res://scenes/river_lab.tscn").instantiate()
	root.add_child(lab)
	var view = lab.get_node("RiverView")
	view.set_physics_process(false)
	view.hull.balance.steady = true # Mide el agua, no el equilibrio.
	var dt := 0.1
	var passive := Vector2.ZERO
	for tick in 21:
		passive = view.water.drift(view, passive, dt)
	Input.action_press("ui_left")
	view._physics_process(dt)
	var left_angle: float = view.heading
	Input.action_press("ui_right")
	view._physics_process(dt)
	var opposite_keys_cancel: bool = view.heading <= left_angle + 0.001
	Input.action_release("ui_left")
	for i in 8:
		view._physics_process(dt)
	Input.action_release("ui_right")
	var turning_back: bool = view.heading > left_angle
	var released_heading: float = view.heading
	view._physics_process(dt)
	var overshoots: bool = view.heading > released_heading
	for i in 10:
		view._physics_process(dt)
	var ok: bool = (left_angle < 0 and opposite_keys_cancel and turning_back and overshoots
		and passive.is_equal_approx(Vector2(view.downstream, view.cross_stream)))
	if not ok:
		print("Giro ", left_angle, " cancel ", opposite_keys_cancel, " vuelve ", turning_back, " pasa ", overshoots, " pose ", view.downstream, ",", view.cross_stream, " pasiva ", passive)
		push_error("El giro no respeta el input relativo o alteró la deriva.")
	# Tras corregir, el casco queda de costado un instante y luego se alinea despacio.
	# En una recta y sin rocas en el camino.
	var coast: Array = view.headlands.duplicate()
	var every: Array = view.rocks.duplicate()
	view.headlands.clear()
	view.rocks.clear()
	view.water.configure(view, view.rocks, view.shelters)
	view.downstream = 1200.0
	view.cross_stream = 0.0
	view.paddle_velocity = Vector2.ZERO
	view.heading = PI / 2
	Input.action_press("ui_up")
	view._physics_process(dt)
	Input.action_release("ui_up")
	for i in 4:
		view._physics_process(dt)
	var held_lateral := absf(wrapf(view.heading - PI / 2, -PI, PI)) < 0.08
	ok = ok and held_lateral
	var flow_heading: float = view.kayak_water(Vector2(view.downstream, view.cross_stream)).angle()
	# Medir antes de la curva: ahí el agua cambia de rumbo y el casco todavía no tuvo
	# tiempo de acomodarse.
	for i in 57:
		view._physics_process(dt)
	flow_heading = view.kayak_water(Vector2(view.downstream, view.cross_stream)).angle()
	var aligned := absf(wrapf(view.heading - flow_heading, -PI, PI))
	aligned = minf(aligned, absf(wrapf(view.heading - flow_heading - PI, -PI, PI)))
	ok = ok and aligned < 0.35
	if not held_lateral or aligned >= 0.35:
		print("Lateral ", held_lateral, " alineado ", aligned, " rumbo ", view.heading)
	view.headlands.assign(coast)
	view.rocks.assign(every)
	view.water.configure(view, view.rocks, view.shelters)
	# El primer segundo acelera poco; el pico llega después y a los 4–5 s la velocidad baja.
	view.downstream = 400.0
	view.cross_stream = 0.0
	view.heading = PI / 2
	view.paddle_velocity = Vector2.ZERO
	view.hull.paddle_time = 0.0
	# Sólo la potencia: remando de lado, la orilla llega antes que el pico.
	Input.action_press("ui_up")
	for i in 6:
		view.hull.drive(view, dt, true)
	var early_speed: float = view.paddle_velocity.length()
	for i in 24:
		view.hull.drive(view, dt, true)
	var peak_speed: float = view.paddle_velocity.length()
	for i in 36:
		view.hull.drive(view, dt, true)
	var cruise_speed: float = view.paddle_velocity.length()
	Input.action_release("ui_up")
	ok = ok and early_speed < peak_speed * 0.7 and cruise_speed < peak_speed * 0.85 and peak_speed > view.paddle_speed * 0.8
	if early_speed >= peak_speed * 0.7 or cruise_speed >= peak_speed * 0.85:
		print("Remada ", early_speed, " pico ", peak_speed, " crucero ", cruise_speed)
	for i in 12:
		view._physics_process(dt)
	# Mientras rema, el rumbo de costado se conserva.
	view.downstream = 400.0
	view.cross_stream = 0.0
	view.heading = PI / 2
	Input.action_press("ui_up")
	for i in 8:
		view._physics_process(dt)
	ok = ok and is_equal_approx(view.heading, PI / 2)
	Input.action_release("ui_up")
	view.hull.place(400.0, 0.0, PI / 2)
	var before_paddle := Vector2(view.downstream, view.cross_stream)
	var unpowered: Vector2 = view.water.step(view, before_paddle, dt)
	Input.action_press("ui_up")
	view._physics_process(dt)
	var paddled: bool = view.cross_stream > unpowered.y and is_equal_approx(view.downstream, unpowered.x)
	Input.action_release("ui_up")
	Input.action_press("ui_down")
	for i in 12:
		view._physics_process(dt)
	Input.action_release("ui_down")
	ok = ok and paddled and view.paddle_velocity.is_zero_approx()
	Input.action_press("ui_up")
	for side in [-1, 1]:
		# Probar el límite de tierra en una orilla despejada, no contra un bloque.
		view.downstream = 1510
		view.cross_stream = side * 108
		view.paddle_velocity = Vector2.ZERO
		view.heading = side * PI / 2
		var closest := INF
		for i in 18:
			view._physics_process(dt)
			var edge: float = (view.bank_y_at(view.downstream, view.NEAR_EDGE) - view.HULL_CLEARANCE if side == 1
				else view.bank_y_at(view.downstream, view.FAR_EDGE) + view.HULL_CLEARANCE)
			var gap: float = side * (edge - view.cross_stream)
			ok = ok and gap > -0.001
			closest = minf(closest, absf(gap))
		ok = ok and closest < 0.001
	Input.action_release("ui_up")
	# Entrar remando desde la boca, soltar y salir hacia el centro.
	ok = ok and view.flow_at(1500, view.bank_y_at(1500, view.NEAR_EDGE) - 5) < view.current_speed
	view.downstream = 1080.0
	view.cross_stream = -110.0
	view.paddle_velocity = Vector2.ZERO
	view.heading = -PI / 2 + 0.3 # La proa apenas río abajo, como se entra a un eddy.
	Input.action_press("ui_up")
	for i in 16:
		view._physics_process(dt)
	Input.action_release("ui_up")
	# Al entrar, el retorno gira la proa río arriba. Al soltar, el casco se
	# acomoda y en el último segundo la bahía debe tenerlo casi quieto.
	for i in 26:
		view._physics_process(dt)
	var settled: float = view.downstream
	for i in 10:
		view._physics_process(dt)
	var held_in_bay: bool = absf(view.downstream - settled) < view.current_speed * 0.1
	# En el centro de la bahía debe remontar.
	view.hull.place(1165.0, -172.0, -PI / 2)
	var furthest: float = view.downstream
	for i in 36:
		view._physics_process(dt)
		furthest = maxf(furthest, view.downstream)
	var returned_slowly: bool = held_in_bay and furthest - view.downstream > 2.0
	view.heading = PI / 2
	Input.action_press("ui_up")
	for i in 24:
		view._physics_process(dt)
	Input.action_release("ui_up")
	var x_outside: float = view.downstream
	view._physics_process(dt)
	ok = ok and returned_slowly and view.downstream - x_outside > view.current_speed * dt * 0.5
	if not ok:
		print("Antes de la vuelta: ", returned_slowly, " salida ", view.downstream - x_outside)
	view.downstream = 0.0
	view.cross_stream = 0.0
	view.paddle_velocity = Vector2.ZERO
	# Cada curva dobla lo que pide el mapa y la recta que sigue mide lo suyo.
	for turn in view.course.turns:
		ok = ok and absf(angle_difference(view.bend_angle(turn.from) + turn.turn, view.bend_angle(turn.to))) < 0.001
		ok = ok and (view.river_point(turn.to, 0) as Vector2).distance_to(view.river_point(turn.to - 1.0, 0)) < 1.001
	var run: Vector2 = view.river_point(3300, 0) - view.river_point(2500, 0)
	ok = ok and absf(run.length() - 800.0) < 0.01 and absf(rad_to_deg(run.angle()) + 80.0) < 0.1
	# La vena angular no tiene por qué seguir el centro ni terminar la vuelta.
	# Probar el mismo paso que un flotante en ambas curvas y en la costura.
	# En agua libre: el casco no tiene que tocar ninguna roca, y sin olas, que lo empujan.
	var trains: Array = view.slope.trains.duplicate()
	view.slope.trains.clear()
	view.hull.place(0.0, 0.0, view.heading)
	for s: float in [view.course.turns[0].from + 300, view.course.turns[2].from + 200, view.reach_length - 1]:
		view.downstream = s
		view.cross_stream = 0.0
		var before: Vector2 = view.boat_position()
		var expected: Vector2 = view.water.step(view, Vector2(s, 0), dt)
		view._physics_process(dt)
		ok = ok and absf(view.downstream - fposmod(expected.x, view.reach_length)) < 0.002
		ok = ok and absf(view.cross_stream - expected.y) < 0.002
		var after: Vector2 = view.boat_position()
		if expected.x > view.reach_length:
			after += view.river_point(view.reach_length, 0)
		ok = ok and before.distance_to(after) <= view.current_speed * dt + 0.1
	# Con las olas, subirlas cuesta: a la deriva se tarda más en cruzar la tanda.
	var crossing := []
	for waves: Array in [[], trains]:
		view.slope.trains.assign(waves)
		var train = trains[-1]
		view.hull.place(train.start - 30.0, train.middle(train.start), view.bend_angle(train.start))
		var ticks := 0
		while view.downstream < train.finish and ticks < 300:
			view._physics_process(dt)
			ticks += 1
		crossing.append(ticks)
	ok = ok and crossing[1] > crossing[0] and crossing[1] < 300
	print("Cruzar la tanda a la deriva: %.1f s sin olas, %.1f s con olas" % [crossing[0] * dt, crossing[1] * dt])
	for rock in view.rocks:
		var before_rock := ok
		ok = ok and rock.wake_point(0, -1).is_equal_approx(rock.at + Vector2(rock.shoulder_x, rock.shoulders.x))
		ok = ok and rock.wake_point(0, 1).is_equal_approx(rock.at + Vector2(rock.shoulder_x, rock.shoulders.y))
		var wider: bool = rock.wake_point(0.8, 1).y - rock.wake_point(0.8, -1).y > rock.wake_point(0.2, 1).y - rock.wake_point(0.2, -1).y
		ok = ok and wider != rock.flanked
		var near_drag := 0.0
		for t: float in [0.1, 0.9]:
			var edge_point: Vector2 = rock.wake_point(t, rock.coast_side)
			if rock.bypass_side == 0:
				var profile = view.NEAR_EDGE if rock.coast_side > 0 else view.FAR_EDGE
				ok = ok and absf(edge_point.y - view.bank_y_at(edge_point.x, profile) - rock.coast_gap) < 0.001
			var out_step := Vector2(0, rock.coast_side)
			var drag: float = absf(rock.entry_drag(edge_point + out_step, edge_point))
			ok = ok and is_zero_approx(rock.entry_drag(edge_point, edge_point + out_step))
			if t < 0.5:
				near_drag = drag
			else:
				ok = ok and drag > near_drag and drag < 1
		# Entrar de costado: hasta en un reparo pequeño queda libre la proa.
		view.heading = PI / 2
		var core: Vector2 = rock.wake_point(0.55, 0)
		view.downstream = core.x
		view.cross_stream = core.y
		var bow_held: Vector2 = view.hull.end_hold(view, view.hull.end_world(view, view.hull.BOW))
		var stern_held: Vector2 = view.hull.end_hold(view, view.hull.end_world(view, -view.hull.STERN))
		# Si el casco cae encima de otra roca, lo mueve ese choque y no el reparo.
		var on_rock := false
		for other in view.rocks:
			if other != rock and other.separation(view.river_point(other.at.x, other.at.y), view.boat_position(), view.heading).length() >= 0.01:
				on_rock = true
		# Detrás de una roca de costa chica el reparo queda contra la orilla: el casco no llega.
		var profile_here = view.FAR_EDGE if rock.rooted < 0 else view.NEAR_EDGE
		var ashore: bool = rock.rooted != 0 and absf(core.y - view.bank_y_at(core.x, profile_here)) < view.HULL_CLEARANCE
		var end_held: bool = absf(bow_held.x - stern_held.x) >= 0.28
		view._physics_process(dt)
		# En la estela el centro remonta. Si una punta queda sujeta, el pliegue puede moverlo.
		# Una estela más angosta que el casco no puede sostenerlo; el agua sí remonta en todas.
		var too_thin: bool = rock.wake_point(0.55, 1).y - rock.wake_point(0.55, -1).y < 8.0
		var back: float = view.water.velocity(view, core.x, core.y).dot(view.base_velocity(core.x, core.y))
		ok = ok and (back < 0 or (ashore and back <= 0)) # Contra la tierra está quieta.
		ok = ok and (view.downstream < core.x or end_held or too_thin or on_rock or ashore)
		if view.downstream >= core.x and not end_held and not too_thin and not on_rock and not ashore:
			print("Retorno ", core, " -> ", view.downstream)
		for p: Vector2 in [rock.wake_point(-0.2, 0), rock.wake_point(0.5, 1.2), rock.wake_point(1.1, 0)]:
			# Otra roca sí puede abrigar un punto exterior a esta estela.
			ok = ok and is_zero_approx(rock.shelter(p))
		view.heading = 0
		view.downstream = rock.at.x - rock.radius - 65
		view.cross_stream = rock.at.y
		var center: Vector2 = view.river_point(rock.at.x, rock.at.y)
		for tick in 20:
			view._physics_process(dt)
			ok = ok and rock.separation(center, view.boat_position(), view.heading).length() < 0.01
			if rock.separation(center, view.boat_position(), view.heading).length() >= 0.01:
				print("Contacto ", rock.at, " en ", view.boat_position())
		if before_rock and not ok:
			print("Falló la roca en ", rock.at)
	# El pozo queda del lado de afuera y no es más angosto que lo hondo de una recta.
	var straight: float = view.course.turns[0].from - 200.0
	var bends: Array = view.course.turns.map(func(turn): return turn.from + turn.length * 0.8)
	for s: float in [0.0, 1160.0, straight, view.reach_length] + bends:
		var left: float = view.bank_y_at(s, view.FAR_EDGE)
		var right: float = view.bank_y_at(s, view.NEAR_EDGE)
		var band: Vector2 = view.Bed.deep_band(view, s, left, right)
		var axis := inverse_lerp(left, right, (band.x + band.y) * 0.5)
		var span := (band.y - band.x) / (right - left)
		if s in bends:
			ok = ok and (axis - 0.5) * -signf(view.course.stretch_at(s).turn) > 0.2 and span > 0.3
		elif s == straight:
			ok = ok and absf(axis - 0.5) < 0.1 and span > 0.2
		for shore: float in [left, right]:
			var inner := band.x if shore == left else band.y
			for fraction: float in [0.0, 0.1, 0.5, 0.53, 0.99]:
				var depth: float = view.Bed.depth_at(view, s, lerpf(shore, inner, fraction))
				var level := 0 if fraction == 0 else (1 if fraction < view.Bed.MID_START else 2)
				ok = ok and is_equal_approx(depth, view.Bed.DEPTH[level])
		for fraction: float in [0.1, 0.5, 0.9]:
			ok = ok and is_equal_approx(view.Bed.depth_at(view, s, lerpf(band.x, band.y, fraction)), view.Bed.DEPTH[3])
	if not ok:
		push_error("Falló la prueba de controles, deriva, orillas o profundidad.")
	quit(0 if ok else 1)
