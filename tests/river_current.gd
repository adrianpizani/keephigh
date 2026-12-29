extends SceneTree

# La corriente del mapa, con puntos que flotan: la vena no cruza tierra, los
# eddies devuelven, las orillas quietas retienen y nada se mete en una roca.
const DT := 1.0 / 30.0


func _initialize() -> void:
	check.call_deferred()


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


# Suelta tres puntos desde el inicio: nunca salen del agua ni entran en una roca.
func floats_stay_wet(view) -> bool:
	var ok := true
	for lateral: float in [-60.0, 0.0, 60.0]:
		var p := Vector2(0.0, view.channel_y(0.0) + lateral)
		for tick in 3000:
			p = view.water.drift(view, p, DT)
			if p.x >= view.REACH_LENGTH:
				break
			if tick % 20 != 0:
				continue
			ok = ok and p.y >= view.bank_y_at(p.x, view.FAR_EDGE) and p.y <= view.bank_y_at(p.x, view.NEAR_EDGE)
			for rock in view.rocks:
				if absf(rock.at.x - p.x) < 100:
					ok = ok and rock.contact(view.river_point(p.x, p.y) - view.river_point(rock.at.x, rock.at.y))[0] >= 4.98
		print("Suelto a %d del centro: llega a %d" % [lateral, p.x])
	return ok


# En un escalón, lo que sobresale deja libre la franja profunda, y contra la costa
# o está calzado o deja pasar al kayak.
func ledge_rocks_leave_line(view) -> bool:
	var ok := true
	for rock in view.rocks:
		if rock.ledge <= 0.0:
			continue
		var from: float = rock.at.y + rock.shoulders.x
		var to: float = rock.at.y + rock.shoulders.y
		var left: float = view.bank_y_at(rock.at.x, view.FAR_EDGE)
		var right: float = view.bank_y_at(rock.at.x, view.NEAR_EDGE)
		var band: Vector2 = view.Bed.deep_band(view, rock.at.x, left, right)
		var trapped := false
		for gap: float in [from - left, right - to]:
			trapped = trapped or (gap > view.HULL_CLEARANCE and gap < view.HULL_CLEARANCE + 30.0)
		if trapped or (to > band.x and from < band.y):
			print("Roca en %s: de %d a %d, canal %s" % [rock.at, from, to, band])
			ok = false
	return ok


func check() -> void:
	var lab = load("res://scenes/river_lab.tscn").instantiate()
	root.add_child(lab)
	var view = lab.get_node("RiverView")
	view.set_physics_process(false)
	# El cauce solo: una roca cerca cambia la orilla, y eso está bien.
	var bare = view.Field.new()
	bare.configure(view, [], view.bends, true)
	var ok := true
	for part: Array in [
		["la vena cruza tierra", spine_inside(view, view.water)],
		["el eddy de la curva no devuelve", coastal_eddy(view, view.water)],
		["no se distinguen orilla quieta y expuesta", quiet_vs_exposed_bank(view, bare)],
		["un punto suelto salió del agua o entró en una roca", floats_stay_wet(view)],
		["una roca tapa la línea o arma una trampa en un escalón", ledge_rocks_leave_line(view)],
	]:
		if not part[1]:
			ok = false
			push_error("Corriente: " + part[0])
	quit(0 if ok else 1)
