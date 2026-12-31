extends SceneTree


# Quien maneja en esta parte: canteo, apoyo y remada fijos.
class Leaning:
	var edge := 0.0
	var brace := false
	var high := false
	var paddle := false

	func command(_view, hull) -> void:
		hull.orders.edge = edge
		hull.orders.brace = brace
		hull.orders.high_brace = high
		hull.orders.paddle = paddle


# Hacia dónde apunta el «arriba» de una pieza: 0, derecha; positivo, cae hacia la derecha.
func tilt(up: Vector3, heading: float) -> float:
	return rad_to_deg(asin(clampf(up.dot(Vector3(-sin(heading), 0, cos(heading))), -1.0, 1.0)))


# Canteando se inclina el bote y no el cuerpo, también al remar. Apoyando, la hoja de ese
# lado queda plana sobre el agua, y no se rema.
func edges(view) -> bool:
	var ok := true
	var model = view.model
	var who := Leaning.new()
	view.driver = who
	for side: float in [-1.0, 1.0]:
		for kind in ["quieto", "remando", "apoyando", "apoyo alto"]:
			view.hull.place(1300.0, 0.0, 0.0)
			who.edge = side
			who.paddle = kind != "quieto"
			who.brace = kind == "apoyando"
			who.high = kind == "apoyo alto"
			for i in 60:
				view._physics_process(1.0 / 60.0)
			view.craft.queue_redraw()
			await process_frame
			await process_frame
			var heading: float = view.hull.heading
			var boat := tilt(model.pivot.global_basis.y.normalized(), heading) * side
			var bone: int = model.skeleton.find_bone("Root")
			var body := tilt((model.skeleton.global_transform * model.skeleton.get_bone_global_pose(bone)).basis.y.normalized(), heading) * side
			var wanted := {"quieto": "Deriva", "remando": "Remada", "apoyando": "ApoyoDerecho" if side > 0.0 else "ApoyoIzquierdo",
				"apoyo alto": "ApoyoAltoDerecho" if side > 0.0 else "ApoyoAltoIzquierdo"}
			if model.player.current_animation != wanted[kind] or boat < 15.0 or body > boat - 10.0:
				print("Canteo ", side, " ", kind, ": ", model.player.current_animation, " bote ", boat, " cuerpo ", body)
				ok = false
			if who.brace or who.high:
				var blade: MeshInstance3D = model.pivot.find_child("PaddleBladeR" if side > 0.0 else "PaddleBladeL", true, false)
				var center: Vector3 = blade.global_transform * blade.get_aabb().get_center()
				var out := center.dot(Vector3(-sin(heading), 0, cos(heading))) * side
				if out < 18.0 or absf(center.y) > 6.0 or view.hull.paddle_velocity.length() > 0.01:
					print("Apoyo ", side, ": hoja a ", out, " del bote y a ", center.y, " del agua")
					ok = false
	who.edge = 0.0
	who.brace = true
	who.high = true
	view._physics_process(1.0 / 60.0)
	return ok and not view.hull.bracing()


# Desequilibrio, vuelco, roll y nado: cada momento muestra lo suyo, la cabeza queda bajo el
# agua o afuera según toque, y mientras tanto no se rema.
func capsizes(view) -> bool:
	var ok := true
	var model = view.model
	var who := Leaning.new()
	who.paddle = true
	view.driver = who
	view.hull.place(1300.0, 0.0, 0.0)
	for turn in 2: # Una caída para cada lado.
		# Tecla, segundos, animación y si la cabeza tiene que estar afuera.
		for step: Array in [
			[KEY_V, 1.0, ["Desequilibrio"], true],
			[0, 3.6, ["Volcado"], false],
			[KEY_B, 1.0, ["RollFallidoIzquierdo", "RollFallidoDerecho"], null],
			[0, 1.6, ["Volcado"], false],
			[KEY_V, 1.0, ["RollIzquierdo", "RollDerecho"], null],
			[0, 1.8, ["Remada"], true],
			[KEY_V, 3.5, ["VuelcoIzquierdo", "VuelcoDerecho"], null],
			[0, 1.5, ["Volcado"], false],
			[KEY_M, 0.6, ["Salida"], null],
			[0, 1.5, ["Nado"], true],
			[KEY_V, 0.5, ["Remada"], true],
		]:
			if step[0] == KEY_V and view.hull.swimmer.active:
				view.hull.place(1300.0, 0.0, 0.0)
			elif step[0]:
				view.hull.capsize.press(step[0])
			for i in roundi(step[1] * 60.0):
				view._physics_process(1.0 / 60.0)
			view.craft.queue_redraw()
			await process_frame
			await process_frame
			# Nadando se dibujan por separado, cada uno en su lugar.
			var swimming: bool = step[2][0] == "Nado"
			var body = view.swimmer_model if swimming else model
			var head: MeshInstance3D = body.pivot.find_child("Cabeza", true, false)
			var height: float = (head.global_transform * head.get_aabb().get_center()).y
			var gap: float = view.hull.position(view).distance_to(view.boat_position())
			var wrong: bool = not String(body.player.current_animation) in step[2]
			wrong = wrong or (step[3] != null and (height > 3.0) != step[3])
			wrong = wrong or (gap > 15.0) != swimming or head.is_visible_in_tree() == false
			wrong = wrong or model.boat.is_visible_in_tree() == false or model.paddler.visible == swimming
			wrong = wrong or view.hull.orders.paddle != (step[2][0] == "Remada")
			if wrong:
				print("Vuelco ", step[2], ": ", body.player.current_animation, " cabeza a ", height, " del agua, separada ", gap)
				ok = false
	return ok


func _initialize() -> void:
	call_deferred("check_model")


func check_model() -> void:
	var lab := preload("res://scenes/river_lab.tscn").instantiate()
	root.add_child(lab)
	var view = lab.get_node("RiverView")
	view.set_physics_process(false)
	view.hull.balance.steady = true # Mira las animaciones del gobierno, no el equilibrio.
	if view.model == null or view.model.player == null:
		push_error("No se cargó craft.glb.")
		quit(1)
		return
	var model = view.model
	var ok := true
	# Toda instancia de la tabla tiene su animación dentro del GLB, en bucle salvo las que
	# ocurren una vez, que siguen a la física para saber cuándo terminan.
	for instance in model.Animations.TABLE:
		var animation: StringName = model.Animations.TABLE[instance].animation
		if not model.player.has_animation(animation):
			print("Falta la animación ", animation, " de ", instance)
			ok = false
		elif (model.player.get_animation(animation).loop_mode == Animation.LOOP_LINEAR) == model.Animations.TABLE[instance].get("once", false):
			print("Bucle cambiado: ", animation)
			ok = false
		elif model.Animations.TABLE[instance].get("once", false) and model.Animations.TABLE[instance].phase == &"":
			print("Ocurre una vez y no sigue a la física: ", animation)
			ok = false
	# Proa y popa del modelo sobre las puntas que usa la física.
	var hull_mesh: MeshInstance3D = model.pivot.find_child("Hull", true, false)
	var box: AABB = model.outline(hull_mesh, hull_mesh.global_transform)
	if absf(box.end.x - view.hull.BOW) > 0.1 or absf(box.position.x + view.hull.STERN) > 0.1:
		print("Puntas del casco ", box.position.x, " a ", box.end.x)
		ok = false
	# La remada sigue la fase del casco; al soltar vuelve la deriva.
	Input.action_press("ui_up")
	for i in 100:
		view._physics_process(1.0 / 60.0)
	var player: AnimationPlayer = model.player
	var progress := player.current_animation_position / player.current_animation_length
	var gap := absf(wrapf(progress - view.hull.stroke_phase / TAU, -0.5, 0.5))
	if player.current_animation != "Remada" or gap > 0.02:
		print("Remando: ", player.current_animation, " desfase ", gap)
		ok = false
	Input.action_release("ui_up")
	for i in 60:
		view._physics_process(1.0 / 60.0)
	if player.current_animation != "Deriva":
		print("Al soltar: ", player.current_animation)
		ok = false
	# Cada giro barre con la hoja de afuera; remar gana y al soltar termina.
	for turn: Array in [["ui_left", "BarridoDerecho", "PaddleBladeR", 1.0], ["ui_right", "BarridoIzquierdo", "PaddleBladeL", -1.0]]:
		Input.action_press(turn[0])
		for i in 25:
			view._physics_process(1.0 / 60.0)
		# Las piezas unidas a huesos se acomodan al terminar el cuadro.
		await process_frame
		await process_frame
		var blade: MeshInstance3D = model.pivot.find_child(turn[2], true, false)
		var center: Vector3 = model.pivot.global_transform.affine_inverse() * blade.global_transform * blade.get_aabb().get_center()
		if player.current_animation != turn[1] or center.z * turn[3] < 8.0 or center.y > 3.0:
			print(turn[0], ": ", player.current_animation, " hoja en ", center)
			ok = false
		Input.action_press("ui_up")
		view._physics_process(1.0 / 60.0)
		if player.current_animation != "Remada":
			print("Girar y remar: ", player.current_animation)
			ok = false
		Input.action_release("ui_up")
		Input.action_release(turn[0])
		for i in 90:
			view._physics_process(1.0 / 60.0)
		if player.current_animation != "Deriva":
			print("Al terminar el giro: ", player.current_animation)
			ok = false
	ok = await edges(view) and ok
	ok = await capsizes(view) and ok
	if not ok:
		push_error("El modelo del kayak no acompaña al casco.")
	quit(0 if ok else 1)
