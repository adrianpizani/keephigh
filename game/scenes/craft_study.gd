extends Node2D

# Estudio del kayak y del kayakista. Usa el mismo dibujo y la misma pose que el mapa.
const Hull := preload("res://scenes/river_hull.gd")
var hull := Hull.new()
var driver = preload("res://scenes/craft_keyboard.gd").new()
const Model := preload("res://scenes/craft_model.gd")
var model := Model.new()
var turn_degrees_per_second := 100.0
var close_view := true
var slow := false
var spinning := false
@onready var camera: Camera2D = $StudyCamera
@onready var title: Label = $"../HUD/Title"


func _ready() -> void:
	add_child(model)
	hull.place(0.0, 0.0, 0.15)
	apply_view()
	show_title()


func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode == KEY_E or event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		get_tree().change_scene_to_file.call_deferred("res://scenes/river_lab.tscn")
		return
	elif event.keycode == KEY_Z:
		close_view = not close_view
		apply_view()
	elif event.keycode == KEY_X:
		slow = not slow
	elif event.keycode == KEY_G:
		spinning = not spinning
	elif event.keycode == KEY_N:
		# Control del jugador y después cada instancia de la tabla. Las del vuelco no: sin el
		# giro del casco no dicen nada, y se ven con V.
		var names: Array = [&""] + Model.Animations.TABLE.keys().filter(func(key): return not Hull.Capsize.owns(key))
		model.preview = names[(names.find(model.preview) + 1) % names.size()]
	elif event.keycode == KEY_R:
		hull.place(0.0, 0.0, 0.15)
		spinning = false
	elif not hull.capsize.press(event.keycode):
		return
	show_title()
	get_viewport().set_input_as_handled()
	queue_redraw()


func _physics_process(delta: float) -> void:
	var dt: float = delta * (0.28 if slow else 1.0)
	driver.command(self, hull)
	hull.lose_balance(dt)
	hull.steer(self, dt)
	hull.lean(dt)
	if spinning and is_zero_approx(hull.turn_rate):
		hull.heading = wrapf(hull.heading + dt * 0.7, -PI, PI)
	var paddling: bool = hull.orders.paddle and not hull.bracing()
	if paddling:
		hull.paddle_time += dt
	else:
		hull.paddle_time = 0.0
	hull.pose_paddler(dt, paddling)
	model.advance(hull, dt)
	camera.position = iso(hull.position(self), 6.0)
	show_title()
	queue_redraw()


func apply_view() -> void:
	var zoom := 5.6 if close_view else 1.0
	camera.zoom = Vector2(zoom, zoom)
	camera.position = iso(hull.position(self), 6.0)


func show_title() -> void:
	var pose := "%s (fija)" % model.preview if model.preview else str(hull.instance)
	var scale_name := "cerca" if close_view else "escala del mapa"
	var pace := "lento" if slow else "ritmo normal"
	title.text = "Keep High — Estudio del kayak · %s · %s · %s\n← → girar · ↑ remar · A D cantear · Espacio apoyo bajo · F apoyo alto · V volcar (después: V roll, B roll fallido, M nadar)\nZ zoom · X lento · G girar solo · N instancia · R reiniciar · E volver al río" % [pose, scale_name, pace]


func river_point(along: float, across: float) -> Vector2:
	return Vector2(along, across)


func iso(p: Vector2, height: float) -> Vector2:
	return Vector2((p.x - p.y) * cos(PI / 6.0), (p.x + p.y) * 0.5 - height)


func _draw() -> void:
	var water := PackedVector2Array([
		Vector2(-2000, -2000), Vector2(2000, -2000), Vector2(2000, 2000), Vector2(-2000, 2000)
	])
	draw_colored_polygon(water, Color("#2a6f78"))
	var patch := PackedVector2Array()
	for i in 28:
		var angle := TAU * float(i) / 28.0
		patch.append(iso(Vector2(cos(angle) * 58.0, sin(angle) * 42.0), 0.0))
	draw_colored_polygon(patch, Color("#34808a"))
	model.draw(self, hull)
