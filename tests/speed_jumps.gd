extends SceneTree

# El casco no debe cambiar de velocidad de golpe por el agua, la costa o una
# eddyline. Los choques con rocas quedan fuera: son la etapa 2.
const DT := 1.0 / 60
const LIMIT := 25.0


func _initialize() -> void:
	call_deferred("check_jumps")


func check_jumps() -> void:
	var lab := preload("res://scenes/river_lab.tscn").instantiate()
	root.add_child(lab)
	var view = lab.get_node("RiverView")
	view.set_physics_process(false)
	view.hull.balance.steady = true # Mide el agua, no el equilibrio.
	var ok := joints(view)
	ok = eddylines(view) and ok
	view.rocks.clear()
	view.water.configure(view, [], view.shelters)
	view.water.holes = []
	ok = joints(view) and ok
	ok = shores(view) and ok
	if not ok:
		push_error("El casco cambia de velocidad de golpe.")
	quit(0 if ok else 1)


# Al cruzar cada unión de tramos el agua gira, pero de a poco.
func joints(view) -> bool:
	var worst := 0.0
	var places := [230.0, 330.0, 510.0, 700.0, 850.0, 990.0, 1160.0, 1370.0]
	if view.rocks.is_empty(): # Sin rocas, en todo el río.
		places = range(10, int(view.reach_length) - 10, 10)
	for turn in view.course.turns:
		places.append_array([turn.from, turn.from + turn.length * 0.5, turn.to - 1.0])
	for joint: float in places:
		var before: Vector2 = view.kayak_water(Vector2(joint - 1, 0))
		var after: Vector2 = view.kayak_water(Vector2(joint + 1, 0))
		worst = maxf(worst, before.distance_to(after))
	print("Uniones de tramos, mayor cambio en 2 unidades: ", worst)
	return worst < LIMIT * 0.5


# El freno de la línea crece y se apaga de a poco, y cobra lo mismo que antes.
func eddylines(view) -> bool:
	var ok := true
	for rock in view.rocks:
		var band := clampf(rock.radius * 0.28, 2, 9)
		var total: float = rock.eased_crossing(3 * band, band) - rock.eased_crossing(-3 * band, band)
		ok = ok and is_equal_approx(total, 2 * band)
		var last := 0.0
		for i in range(-300, 301):
			var at := band * i / 100.0
			var slope: float = (rock.eased_crossing(at + 0.01, band) - rock.eased_crossing(at, band)) / 0.01
			# Nunca devuelve ni invierte el avance, y no se enciende de golpe.
			ok = ok and slope > -0.01 and slope < 1.01 and absf(slope - last) < 0.05
			last = slope
		ok = ok and rock.eddyline_strength(0.999) < 0.01
	return ok


# Remar de frente contra cada costa: frena antes de tocarla y llega a tocarla.
func shores(view) -> bool:
	var ok := true
	for s: float in [1510.0, 2900.0, 5500.0]:
		for side: float in [-1.0, 1.0]:
			var edge: Array = view.FAR_EDGE if side < 0 else view.NEAR_EDGE
			view.hull.place(s, view.bank_y_at(s, edge) - side * (view.HULL_CLEARANCE + 60), view.bend_angle(s) + side * PI / 2)
			view.hull.paddle_time = 2.0
			Input.action_press("ui_up")
			var last: Vector2 = view.boat_position()
			var speed := Vector2.INF
			var worst := 0.0
			var gap := INF
			for i in 180:
				view._physics_process(DT)
				var now: Vector2 = view.boat_position()
				var v := (now - last) / DT
				if speed.is_finite():
					worst = maxf(worst, v.distance_to(speed))
				speed = v
				last = now
				gap = side * (view.bank_y_at(view.downstream, edge) - view.cross_stream) - view.HULL_CLEARANCE
				ok = ok and gap > -0.001
				if gap < 0.001:
					break
			Input.action_release("ui_up")
			print("Costa s ", s, " lado ", side, ": mayor cambio ", worst, ", queda a ", gap)
			ok = ok and worst < LIMIT and gap < 0.001
	return ok
