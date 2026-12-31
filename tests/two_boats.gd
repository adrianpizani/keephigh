extends SceneTree

# Dos kayaks en el mismo río: cada uno sigue sus órdenes y siente su propia agua y su
# propia costa, esté donde esté el del jugador.


# Quien maneja sin teclado: siempre pide lo mismo.
class Fixed:
	var paddle := false
	var left := 0.0
	var right := 0.0

	func _init(row: bool, to_left: float, to_right: float) -> void:
		paddle = row
		left = to_left
		right = to_right

	func command(_view, hull) -> void:
		hull.orders.paddle = paddle
		hull.orders.left = left
		hull.orders.right = right


func _initialize() -> void:
	call_deferred("check_boats")


# Por dónde pasa un segundo kayak que rema contra la costa, con el del jugador quieto en otro lado.
func trip(view, player_at: float, from: float, side: float, who) -> Array:
	view.hull.place(player_at, 0.0, 0.0)
	var other = view.Hull.new()
	other.place(from, 0.0, view.bend_angle(from) + side * PI / 2)
	var path := []
	for i in 240:
		who.command(view, other)
		other.advance(view, 1.0 / 60)
		path.append(Vector3(other.downstream, other.cross_stream, other.heading))
	return path


func check_boats() -> void:
	var lab := preload("res://scenes/river_lab.tscn").instantiate()
	root.add_child(lab)
	var view = lab.get_node("RiverView")
	view.set_physics_process(false)
	var ok := true
	for from: float in [400.0, 1150.0, 2000.0, 3300.0, 6000.0]:
		for side: float in [-1.0, 1.0]:
			var path := trip(view, 700.0, from, side, Fixed.new(true, 0.0, 0.0))
			if path != trip(view, 3000.0, from, side, Fixed.new(true, 0.0, 0.0)):
				ok = false
				print("En ", from, " el segundo kayak depende de dónde está el jugador.")
			for p: Vector3 in path:
				if p.y < view.bank_y_at(p.x, view.FAR_EDGE) or p.y > view.bank_y_at(p.x, view.NEAR_EDGE):
					ok = false
					print("El segundo kayak se salió de su costa en ", p)
					break
	# Las órdenes de uno no mueven al otro, y el teclado no toca al que no maneja.
	var idle := trip(view, 700.0, 2000.0, 1.0, Fixed.new(false, 0.0, 0.0))
	Input.action_press("ui_up")
	Input.action_press("ui_left")
	view._physics_process(1.0 / 60)
	if idle != trip(view, 700.0, 2000.0, 1.0, Fixed.new(false, 0.0, 0.0)):
		ok = false
		print("El teclado movió al segundo kayak.")
	Input.action_release("ui_up")
	Input.action_release("ui_left")
	# Y el del jugador también puede tener otro que lo maneje.
	view.hull.place(2000.0, 0.0, 0.0)
	view.driver = Fixed.new(false, 0.0, 1.0)
	view._physics_process(1.0 / 60)
	ok = ok and view.hull.turn_rate > 0.0
	if not ok:
		push_error("Los kayaks no son independientes entre sí.")
	quit(0 if ok else 1)
