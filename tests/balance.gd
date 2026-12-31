extends SceneTree

# El río vuelca, el jugador se salva, hace el roll o nada hasta la costa. No fija los
# números, que se van a afinar: revisa que cada parte haga lo suyo y en el orden debido.


# Un jugador que ve para dónde se cae y contesta siempre igual.
const Meter := preload("res://scenes/craft_meter.gd")


class Player:
	var answer := "nada"
	var aim := INF # Rumbo que sostiene, respecto del río.
	var asked := {}

	func command(view, hull) -> void:
		var orders = hull.orders
		orders.clear()
		orders.swim = Vector2.ZERO
		if is_finite(aim):
			var off := wrapf(view.bend_angle(hull.downstream) + aim - hull.heading, -PI, PI)
			orders.right = float(off > 0.1)
			orders.left = float(off < -0.1)
		var tilt: float = hull.balance.tilt
		if absf(tilt) > 0.35:
			orders.edge = {"nada": 0.0, "cantea": -signf(tilt), "apoyo a la espuma": -signf(tilt), "apoyo bajo a la espuma": -signf(tilt)}.get(answer, signf(tilt))
			orders.brace = answer in ["apoyo bajo", "apoyo bajo a la espuma"]
			orders.high_brace = answer in ["apoyo alto", "apoyo a la espuma"]
		for order in asked:
			orders.set(order, asked[order])


var ok := true
var view
var player := Player.new()


func expect(right: bool, what: String) -> void:
	if not right:
		print("Mal: ", what)
		ok = false


func start(at: Vector2, aim: float, answer: String) -> void:
	view.hull.place(at.x, at.y, view.bend_angle(at.x) + (aim if is_finite(aim) else 0.0))
	view.hull.balance.energy = 1.0
	player.aim = aim
	player.answer = answer
	player.asked = {}


func run(seconds: float) -> void:
	for i in roundi(seconds * 60.0):
		view._physics_process(1.0 / 60.0)


# Cuánto llegó a inclinarse; 1 es que volcó.
func worst(at: Vector2, aim: float, answer: String, seconds: float) -> float:
	start(at, aim, answer)
	var most := 0.0
	for i in roundi(seconds * 60.0):
		view._physics_process(1.0 / 60.0)
		if view.hull.capsize.stage != &"":
			return 1.0
		most = maxf(most, absf(view.hull.balance.tilt))
	return most


# Cuánto cambia el rumbo en un segundo, en agua pareja y pidiendo eso.
func turned(orders: Dictionary) -> float:
	start(Vector2(1900, 0), INF, "nada")
	player.asked = orders
	var from: float = view.hull.heading
	run(1.0)
	return wrapf(view.hull.heading - from, -PI, PI)


# Qué lado del bote mira río arriba: -1, izquierda; 1, derecha. Se mide con la proa y un
# punto del costado derecho del casco tal como se dibuja, sin usar las cuentas del juego.
func upstream_side() -> float:
	var hull = view.hull
	var right: Vector2 = view.hull.position(view) + Vector2(0, 10).rotated(hull.heading)
	return -signf((right - hull.position(view)).dot(Vector2.from_angle(view.bend_angle(hull.downstream))))


# Canteando fijo hacia un lado, con el agua sola. Cuánto se inclina.
func edged(aim: float, edge: float) -> float:
	start(Vector2(1900, 0), aim, "nada")
	player.asked = {"edge": edge}
	var most := 0.0
	for i in 300:
		view._physics_process(1.0 / 60.0)
		if view.hull.capsize.stage != &"":
			return 1.0
		most = maxf(most, absf(view.hull.balance.tilt))
	return most


func add(a: float, b: float) -> float:
	return a + b


# Cuánto se inclina en las olas, en seis momentos distintos.
func in_waves(aim: float, answer: String) -> Array:
	var all := []
	for i in 6:
		run(0.6)
		all.append(worst(Vector2(4300, 10), aim, answer, 5.0))
	return all


func capsizes(aim: float, answer: String) -> int:
	return in_waves(aim, answer).count(1.0)


func until(stage: StringName, most: float) -> bool:
	for i in roundi(most * 60.0):
		if view.hull.capsize.stage == stage:
			return true
		view._physics_process(1.0 / 60.0)
	return view.hull.capsize.stage == stage


# Boca abajo, espera a que la marca esté donde dice y aprieta.
func try_roll(good: bool) -> void:
	until(&"volcado", 4.0)
	run(view.hull.balance.READY + 0.05)
	for i in 200:
		var off := absf(view.hull.balance.swing_at())
		if (off < 0.05) if good else (off > 0.7):
			break
		view._physics_process(1.0 / 60.0)
	player.asked = {"roll": true}
	run(1.0 / 60.0)
	player.asked = {}


func press(key: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


# El teclado: mantener Espacio no repite el roll, y nadando las flechas llevan hacia ese
# lado de la pantalla.
func check_keys() -> void:
	var keys = preload("res://scenes/craft_keyboard.gd").new()
	var hull = view.hull
	press(KEY_SPACE, true)
	keys.command(view, hull)
	expect(hull.orders.roll and hull.orders.brace, "Espacio no pide el roll")
	keys.command(view, hull)
	expect(not hull.orders.roll and hull.orders.brace, "mantener Espacio repite el roll")
	press(KEY_SPACE, false)
	for arrow: Array in [[KEY_LEFT, Vector2.LEFT], [KEY_RIGHT, Vector2.RIGHT], [KEY_UP, Vector2.UP], [KEY_DOWN, Vector2.DOWN]]:
		press(arrow[0], true)
		keys.command(view, hull)
		expect(view.flat(hull.orders.swim, 0.0).normalized().is_equal_approx(arrow[1]), "nadar con las flechas no va hacia donde apuntan")
		press(arrow[0], false)


func _initialize() -> void:
	call_deferred("check_balance")


func check_balance() -> void:
	var lab := preload("res://scenes/river_lab.tscn").instantiate()
	root.add_child(lab)
	view = lab.get_node("RiverView")
	view.set_physics_process(false)
	view.driver = player
	var hull = view.hull
	# En agua pareja no pasa nada, ni de costado.
	expect(worst(Vector2(1900, 0), PI / 2, "nada", 4.0) < 0.1, "se desequilibra en agua pareja")
	# Las olas de costado vuelcan a quien no hace nada. Bien encaradas o contestando, no. La
	# ola cambia todo el tiempo, así que cuenta cuántas veces de seis.
	expect(capsizes(PI / 2, "nada") >= 4, "olas: sin hacer nada casi nunca vuelca")
	expect(capsizes(0.0, "cantea") == 0, "olas: derecho y canteando vuelca")
	for answer in ["cantea", "apoyo bajo", "apoyo alto"]:
		expect(capsizes(PI / 2, answer) <= 1, "olas: no lo salva " + answer)
	# En un hueco grande se apoya río abajo y alto; el bajo casi no suma, y río arriba vuelca.
	var hole := Vector2(5500, 0)
	expect(worst(hole, INF, "nada", 9.0) == 1.0, "hueco: sin hacer nada no vuelca")
	expect(worst(hole, INF, "apoyo a la espuma", 9.0) < 0.8, "el apoyo alto río abajo no salva en un hueco")
	expect(worst(hole, INF, "apoyo a la espuma", 9.0) < worst(hole, INF, "apoyo bajo a la espuma", 9.0) - 0.15, "en un hueco el apoyo bajo sirve casi como el alto")
	expect(worst(hole, INF, "apoyo alto", 9.0) == 1.0, "en un hueco deja apoyar río arriba")
	# Mientras está en el hueco, el cartel nunca manda a apoyar río arriba.
	start(hole, INF, "nada")
	var misled := false
	while hull.capsize.stage == &"" and hull.downstream < 5700.0:
		run(1.0 / 60.0)
		if hull.balance.in_hole > hull.balance.ON_FOAM and absf(hull.balance.tilt) > 0.3 and not Meter.ON_FOAM.has(hull.balance.cause):
			misled = true
	expect(not misled, "en un hueco el cartel nombra otra cosa")
	# Apoyando no se gira. Sin apoyar, el canto hacia adentro del giro ayuda; hacia afuera, frena.
	var braced := {"edge": 1.0, "high_brace": true}
	expect(is_equal_approx(turned(braced), turned(braced.merged({"right": 1.0}))), "gira mientras apoya")
	var flat := turned({"right": 1.0})
	expect(turned({"right": 1.0, "edge": 1.0}) > flat * 1.1 and turned({"right": 1.0, "edge": -1.0}) < flat * 0.95, "el canto no cambia el giro")
	expect(in_waves(PI / 4, "nada").reduce(add) < in_waves(PI / 4, "al revés").reduce(add), "cantear al revés no empeora")
	# Cantear hacia donde viene el agua la monta en el bote y vuelca, sin que haga falta otra
	# cosa; río abajo, no. A la izquierda y a la derecha da lo mismo.
	for side: float in [-1.0, 1.0]:
		expect(edged(side * PI / 2, side) == 1.0, "cantear río arriba no vuelca")
		expect(upstream_side() == side and hull.capsize.side == side, "vuelca, pero no hacia río arriba")
		expect(hull.balance.cause == "canteaste contra la corriente", "no avisa que canteó contra la corriente")
		expect(edged(-side * PI / 2, side) < 0.1, "cantear río abajo desequilibra")
		expect(upstream_side() == -side, "el canteo de la prueba no era río abajo")
		# Un hueco lo vuelca río arriba, entre por el lado que entre.
		expect(worst(Vector2(5500, 0), side * PI / 2, "nada", 9.0) == 1.0 and hull.capsize.side == side, "el hueco no vuelca río arriba")
	# El cartel avisa antes de volcar, y después deja escrita la causa.
	start(Vector2(4300, 10), PI / 2, "nada")
	var meter: Meter = null
	for node in lab.get_node("HUD").get_children():
		if node is Meter:
			meter = node
	var warned := 0.0
	while hull.capsize.stage == &"" and warned < 9.0:
		run(1.0 / 60.0)
		warned += float(meter.falling(hull.balance) != 0.0) / 60.0
	expect(warned > 0.5 and hull.capsize.stage != &"", "el cartel no avisa antes de volcar")
	expect(meter.why().contains("de costado"), "no dice qué lo volcó")
	# La almohada frena, levanta el lado de la roca y se pasa mejor con apoyo alto hacia ella.
	var pillow := Vector2(2430, 45)
	var loose := worst(pillow, PI / 2, "nada", 9.0)
	var fell: float = hull.capsize.side if loose == 1.0 else 0.0
	expect(loose == 1.0 and fell == 1.0 and hull.balance.cause == hull.balance.PILLOW, "la almohada no vuelca hacia la corriente")
	var held := worst(pillow, PI / 2, "apoyo a la espuma", 9.0)
	expect(held < worst(pillow, PI / 2, "cantea", 9.0) and held < worst(pillow, PI / 2, "apoyo alto", 9.0), "el apoyo alto hacia la roca no es lo que mejor la pasa")
	# Roll que falla, y uno que sale. El que falla gasta un intento y energía.
	start(Vector2(1900, 0), INF, "nada")
	hull.tip_over(1.0)
	try_roll(false)
	expect(hull.capsize.stage == &"roll_fallido" and hull.balance.attempts == 2 and hull.balance.energy < 0.95, "el roll a destiempo no falla")
	try_roll(true)
	expect(hull.capsize.stage == &"roll", "el roll a tiempo no sale")
	expect(until(&"", 4.0), "después del roll no sigue remando")
	run(0.5)
	expect(absf(hull.balance.tilt) < 0.2 and not hull.swimmer.active, "sale del roll desequilibrado")
	# Tres fallidos: nada. El kayakista y el bote van cada uno por su lado.
	start(Vector2(1200, -60), INF, "nada")
	hull.tip_over(-1.0)
	for i in 3:
		try_roll(false)
	expect(until(&"nadando", 6.0) and hull.swimmer.active, "tres rolls fallidos no terminan en el agua")
	expect(view.who() == hull.swimmer, "la cámara no sigue al nadador")
	expect((hull.swimmer.position(view) - hull.position(view)).dot(Vector2(0, 1).rotated(hull.heading)) * hull.capsize.side < 0.0, "sale del lado al que cayó")
	# Hacia la costa que tiene de su lado.
	var out := signf(hull.swimmer.cross_stream - hull.cross_stream)
	player.asked = {"swim": Vector2.from_angle(view.bend_angle(hull.swimmer.downstream) + out * PI / 2)}
	var gap: float = hull.position(view).distance_to(hull.swimmer.position(view))
	run(2.0)
	expect(hull.position(view).distance_to(hull.swimmer.position(view)) > gap + 15.0, "el nadador no se separa del bote")
	# Llega a la costa, le traen el bote y sigue desde ahí, fuera de las rocas.
	expect(until(&"reagrupando", 15.0), "no llega a la costa")
	var landed: float = hull.swimmer.downstream
	player.asked = {}
	expect(until(&"", 7.0) and not hull.swimmer.active, "no recupera el bote")
	expect(absf(hull.downstream - landed) < 600.0 and hull.fits(view, hull.downstream, hull.cross_stream, hull.heading), "sigue en cualquier lado")
	# Sin energía, el grupo lo saca y vuelve al último lugar donde paró.
	start(Vector2(1900, 0), INF, "nada")
	hull.balance.energy = 0.02
	run(1.0)
	hull.balance.energy = 0.02
	hull.tip_over(1.0)
	expect(until(&"afuera", 12.0), "sin energía no queda afuera")
	expect(until(&"", 6.0) and absf(hull.downstream - 1900.0) < 5.0 and hull.balance.energy > 0.5, "no vuelve a donde paró")
	# Al volver no queda nada de lo anterior.
	expect(not hull.swimmer.active and hull.balance.tilt == 0.0, "arranca con restos de lo anterior")
	check_keys()
	if not ok:
		push_error("El equilibrio, el roll o el nado no hacen lo suyo.")
	quit(0 if ok else 1)
