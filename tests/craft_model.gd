extends SceneTree


func _initialize() -> void:
	call_deferred("check_model")


func check_model() -> void:
	var lab := preload("res://scenes/river_lab.tscn").instantiate()
	root.add_child(lab)
	var view = lab.get_node("RiverView")
	view.set_physics_process(false)
	if view.model == null or view.model.player == null:
		push_error("No se cargó craft.glb.")
		quit(1)
		return
	var model = view.model
	var ok := true
	# Toda instancia de la tabla tiene su animación, en bucle, dentro del GLB.
	for instance in model.Animations.TABLE:
		var animation: StringName = model.Animations.TABLE[instance].animation
		if not model.player.has_animation(animation):
			print("Falta la animación ", animation, " de ", instance)
			ok = false
		elif model.player.get_animation(animation).loop_mode != Animation.LOOP_LINEAR:
			print("No está en bucle: ", animation)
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
	if not ok:
		push_error("El modelo del kayak no acompaña al casco.")
	quit(0 if ok else 1)
