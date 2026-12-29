extends SceneTree

# Desnivel: el agua siempre baja (salvo en un hueco, que recupera su altura), la altura de un punto es la de su sección, las
# vueltas empalman y las mallas torcidas no se cruzan.


func _initialize() -> void:
	check.call_deferred()


func check() -> void:
	var river = load("res://scenes/river_lab.tscn").instantiate()
	root.add_child(river)
	var view = river.get_node("RiverView")
	view.set_physics_process(false)
	var slope = view.slope
	var reach: float = view.REACH_LENGTH
	var lap: Vector2 = view.river_point(reach, 0)
	var ok: bool = is_equal_approx(slope.level(reach), slope.level(0.0) - slope.drop)
	var hump: float = slope.Riser.HUMP # Sobre una roca al ras puede subir, apenas.
	var worst := 0.0
	for y: float in [-150.0, 0.0, 150.0]:
		for i in int(reach / 5.0) - 1:
			var s := i * 5.0 + 1.0
			ok = ok and slope.level(s + 5.0, y) - slope.swell(s + 5.0, y) <= slope.level(s, y) - slope.swell(s, y) + (hump if on_flush_rock(view, s, y) else 0.001)
			ok = ok and slope.warp(s + 5.0, y) > slope.warp(s, y)
			var spot: Vector2 = view.river_point(s, y)
			worst = maxf(worst, absf(view.level_at(spot) - slope.level(s, y)))
			worst = maxf(worst, absf(view.level_at(spot + lap) - view.level_at(spot) + slope.drop))
	# Cada roca tapada tiene su hueco, y uno solo.
	ok = ok and slope.holes.size() == view.flush_rocks.size()
	for rock in view.flush_rocks:
		ok = ok and (rock.ledge > 0.0) == is_zero_approx(rock.cover)
	# Cada paso angosto arma su tanda, y el mapa pide otras: baja de a poco, no pisa rocas y empieza y termina en agua plana.
	ok = ok and slope.trains.size() == view.headlands.size() + view.WAVES.size()
	for train in slope.trains:
		var last := INF
		for k in train.count:
			# Cada una se arma y se deshace: cuenta lo más alto que llega en doce segundos.
			var top := 0.0
			for tick in 60:
				train.now = tick * 0.2
				for i in 20:
					var s: float = train.start + train.length * (k + i / 20.0)
					top = maxf(top, train.height(s, train.middle(s)))
			ok = ok and top > 0.5 and top < last * 1.05
			last = top
		ok = ok and is_zero_approx(train.height(train.start, train.middle(train.start))) and is_zero_approx(train.height(train.finish, train.middle(train.finish)))
		for rock in view.rocks:
			ok = ok and is_zero_approx(train.height(rock.at.x, rock.at.y))
	print("Mayor error de altura en el río: %.3f" % worst)
	ok = ok and worst < 0.2
	if not ok:
		push_error("Falló la prueba de desnivel.")
	quit(0 if ok else 1)


func on_flush_rock(view, s: float, y: float) -> bool:
	for rock in view.flush_rocks:
		if absf(s - rock.at.x) < rock.radius * 2.0 and rock.beside(y) < rock.radius * 0.4:
			return true
	return false
