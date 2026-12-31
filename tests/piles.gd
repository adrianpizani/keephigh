extends SceneTree

# Un montón es una roca grande de la costa con otras que le salen: un solo obstáculo, un
# contorno, y ningún lugar por donde el casco se meta entre las piedras.
const DT := 1.0 / 30.0


func _initialize() -> void:
	check.call_deferred()


func check() -> void:
	var lab = load("res://scenes/river_lab.tscn").instantiate()
	root.add_child(lab)
	var view = lab.get_node("RiverView")
	view.set_physics_process(false)
	view.hull.balance.steady = true # Mide el agua, no el equilibrio.
	var ok := true
	var piles: Array = view.rocks.filter(func(rock): return not rock.stones.is_empty())
	ok = ok and piles.size() == view.Map.PILES.size()
	# Todas las recetas, en las dos márgenes y en los dos sentidos: las piedras se tocan y
	# el contorno las abarca.
	for kind: String in view.Rock.PILES:
		for way in 4:
			var side := -1 if way < 2 else 1
			var mirrored := way % 2 == 1
			var rock = view.Rock.new(Vector2(1640, view.bank_y_at(1640, view.FAR_EDGE if side < 0 else view.NEAR_EDGE)), 50.0)
			rock.pile_up(view, kind, side, mirrored)
			for part: PackedVector2Array in rock.parts:
				var whole := Geometry2D.merge_polygons(rock.outline, part)
				ok = ok and whole.size() == 1 and absf(absf(rock.Solid.area(whole[0])) - absf(rock.Solid.area(rock.outline))) < 1.0
			for i in rock.outline.size(): # Las caras miran hacia afuera, también en una entrada.
				var middle: Vector2 = (rock.outline[i] + rock.outline[(i + 1) % rock.outline.size()]) * 0.5
				ok = ok and not Geometry2D.is_point_in_polygon(middle + rock.face_normal(i) * 0.05, rock.outline)
			if not ok:
				print("Montón mal armado: ", kind, " ", side, " ", mirrored)
	# Remar contra cada uno desde cuatro distancias a la orilla, y después soltar.
	for rock in piles:
		var center: Vector2 = view.river_point(rock.at.x, rock.at.y)
		var worst := 0.0
		var touched := 0
		for across: float in [15.0, 30.0, 45.0, 60.0]:
			view.hull.place(rock.at.x - rock.radius - 90.0, rock.at.y - rock.rooted * across, view.bend_angle(rock.at.x) + rock.rooted * 0.25)
			Input.action_press("ui_up")
			for tick in 210:
				if tick == 120:
					Input.action_release("ui_up")
				view._physics_process(DT)
				if view.boat_position().distance_to(center) < rock.radius + 60.0 and rock.contact(view.boat_position() - center)[0] < 45.0:
					touched += 1
				worst = maxf(worst, rock.separation(center, view.boat_position(), view.heading).length())
		print("Montón en %s: lo más que entra el casco, %.3f; junto a la roca, %d pasos" % [rock.at, worst, touched])
		ok = ok and worst < 0.5 and touched > 20
	if not ok:
		push_error("Un montón no se porta como un solo obstáculo.")
	quit(0 if ok else 1)
