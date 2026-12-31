extends SceneTree

# Las maniobras fijas de la etapa 1: salir de un eddy, entrar, ferry y remontar.
const DT := 1.0 / 60.0
var view
var ok := true


func _initialize() -> void:
	call_deferred("check_maneuvers")


func expect(condition: bool, message: String) -> void:
	if not condition:
		print("No se cumple: ", message)
		ok = false


# Rema derecho y devuelve cuántos grados giró el agua la proa.
func paddle(at: Vector2, heading: float, seconds: float) -> float:
	view.hull.place(at.x, at.y, heading)
	var turned := 0.0
	Input.action_press("ui_up")
	for i in int(seconds / DT):
		var before: float = view.heading
		view._physics_process(DT)
		turned += wrapf(view.heading - before, -PI, PI)
	Input.action_release("ui_up")
	return rad_to_deg(turned)


# Segundos que tardan los primeros 25°, sin remar, con la proa a `angle` de río abajo.
func turn_time(at: Vector2, angle: float, action: String) -> float:
	var flow: float = view.kayak_water(at).angle()
	view.hull.place(at.x, at.y, flow + deg_to_rad(angle))
	var before: float = view.heading
	var time := 0.0
	Input.action_press(action)
	while absf(wrapf(view.heading - before, -PI, PI)) < deg_to_rad(25) and time < 5.0:
		view._physics_process(DT)
		time += DT
	Input.action_release(action)
	return time


# Con ángulo positivo, girar a la derecha lleva la proa hacia río arriba y
# girar a la izquierda la deja caer. Con ángulo negativo, al revés.
func check_turning(at: Vector2) -> void:
	print("Segundos para girar 25° (izquierda, derecha) según el ángulo de la proa con río abajo:")
	for angle in [0, 30, 90, 150, 180, -150, -90, -30]:
		var left := turn_time(at, angle, "ui_left")
		var right := turn_time(at, angle, "ui_right")
		print("  %4d: %.2f, %.2f" % [angle, left, right])
		if angle in [0, 180]:
			expect(absf(left - right) < 0.05, "alineado, los dos lados cuestan lo mismo")
		else:
			var against := right if angle > 0 else left
			var easy := left if angle > 0 else right
			expect(against > easy * 1.8, "a %d° cuesta bastante más girar hacia río arriba" % angle)
			expect(against < easy * 4.0, "a %d° el giro difícil sigue siendo posible" % angle)
	var calm: Vector2 = view.shelters.eddies[0].point_at(Vector2(0.0, 0.1))
	var ratio := turn_time(calm, 90, "ui_right") / turn_time(calm, 90, "ui_left")
	print("  en el centro del eddy, difícil / fácil: %.2f" % ratio)
	expect(ratio < 1.35, "en agua casi quieta no hay lado difícil")


func check_maneuvers() -> void:
	var lab := preload("res://scenes/river_lab.tscn").instantiate()
	root.add_child(lab)
	view = lab.get_node("RiverView")
	view.set_physics_process(false)
	view.hull.balance.steady = true # Mide el agua, no el equilibrio.
	# Sin rocas: acá interesa sólo el agua del eddy y de la recta.
	view.rocks.clear()
	view.water.configure(view, [], view.shelters)
	view.water.holes = []

	# Antes de que la corriente choque con la margen de afuera: ahí cambia de rumbo.
	# Salir. El ángulo se mide respecto de la corriente que hay tras la línea.
	var eddy = view.shelters.eddies[0]
	var inside: Vector2 = eddy.point_at(Vector2(-0.4, 0.35))
	var flow: float = view.kayak_water(eddy.point_at(Vector2(-0.4, 1.6))).angle()
	var turns := {}
	for angle in [20, 45, 70, 90]:
		turns[angle] = paddle(inside, flow + PI - deg_to_rad(angle), 3.5)
	print("Salir del eddy, giro de la proa según el ángulo: ", turns)
	expect(absf(turns[20]) < 8.0, "a 20° casi no arrastra")
	expect(turns[45] < -10.0 or turns[45] > 10.0, "a 45° arrastra algo")
	expect(absf(turns[45]) < absf(turns[90]) * 0.5, "a 45° arrastra bastante menos que a 90°")
	expect(absf(turns[70]) > absf(turns[45]), "más ángulo, más arrastre")
	# La proa termina apuntando más río abajo que al salir.
	var start := flow + PI - PI / 2
	var finish := start + deg_to_rad(turns[90])
	expect(cos(finish - flow) > cos(start - flow) + 0.5, "la corriente lleva la proa río abajo")

	# Entrar: el retorno lleva la proa río arriba.
	var outside: Vector2 = eddy.point_at(Vector2(-0.4, 1.9))
	var entry := flow - PI / 2
	var entered := paddle(outside, entry, 3.0)
	print("Entrar al eddy a 90°, giro de la proa: ", entered)
	expect(cos(entry + deg_to_rad(entered) - flow) < -0.15, "al entrar, la proa va río arriba")

	# Donde la vena cambia de rumbo sin eddyline, el casco no se tuerce.
	for i in range(1, view.water.sections.size() - 1, 10):
		var bend: float = view.water.sections[i]
		var middle := Vector2(bend - 40.0, 0.0)
		if view.water.retention(view, Vector2(bend, 0.0)) > 0.0 or bend < 60.0:
			continue
		var twisted := paddle(middle, view.bend_angle(middle.x) + PI / 4, 0.8)
		expect(absf(twisted) < 3.0, "la vena quiebra en %d y tuerce el casco %.0f°" % [bend, twisted])

	# Ferry en la recta larga.
	var s: float = view.course.turns[0].to + 430.0
	var upstream: float = view.bend_angle(s) + PI
	view.hull.place(s, -50.0, upstream - deg_to_rad(30))
	var time := 0.0
	Input.action_press("ui_up")
	while view.cross_stream < 50.0 and time < 12.0:
		view._physics_process(DT)
		time += DT
	Input.action_release("ui_up")
	var lost: float = view.downstream - s
	print("Ferry a 30°: cruza 100 en %.1f s y baja %.0f; a la deriva bajaría %.0f" % [time, lost, time * view.current_speed])
	expect(time < 8.0 and lost < time * view.current_speed * 0.35, "el ferry cruza bajando poco")

	# Remontar: en agua suave se avanza un poco; en la vena, no.
	var left: float = view.bank_y_at(s, view.FAR_EDGE)
	paddle(Vector2(s, left + 45.0), upstream, 8.0)
	var soft: float = s - view.downstream
	var band: Vector2 = view.Bed.deep_band(view, s, left, view.bank_y_at(s, view.NEAR_EDGE))
	paddle(Vector2(s, (band.x + band.y) * 0.5), upstream, 8.0)
	var fast: float = s - view.downstream
	print("Remontar 8 s: agua suave %.0f, vena %.0f" % [soft, fast])
	expect(soft > 15.0 and soft < 160.0, "en agua suave se remonta levemente")
	expect(fast < 0.0, "en la vena no se remonta")
	check_turning(Vector2(s, (band.x + band.y) * 0.5))
	if not ok:
		push_error("La corriente no actúa sobre el casco como se acordó.")
	quit(0 if ok else 1)
