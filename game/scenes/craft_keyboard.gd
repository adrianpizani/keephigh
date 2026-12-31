extends RefCounted

# Quien maneja con el teclado. Cualquier otro que maneje un kayak tiene este mismo
# `command`: mira el río y su casco, y escribe las órdenes de ese cuadro.
var held := {}


func command(view, hull) -> void:
	hull.orders.paddle = Input.is_action_pressed("ui_up")
	hull.orders.left = Input.get_action_strength("ui_left")
	hull.orders.right = Input.get_action_strength("ui_right")
	# Por lugar en el teclado: son las mismas teclas con cualquier distribución.
	hull.orders.edge = float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
	hull.orders.brace = Input.is_physical_key_pressed(KEY_SPACE)
	hull.orders.high_brace = Input.is_physical_key_pressed(KEY_F)
	hull.orders.roll = pressed(KEY_SPACE)
	hull.orders.bail = pressed(KEY_M)
	# Nadando, las flechas llevan hacia ese lado de la pantalla.
	var screen := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	hull.orders.swim = ground(view, screen) if view.has_method("flat") else Vector2.ZERO


# Sólo en el cuadro en que baja: mantenerla no repite.
func pressed(key: Key) -> bool:
	var down := Input.is_physical_key_pressed(key)
	var now: bool = down and not held.get(key, false)
	held[key] = down
	return now


# De la pantalla al suelo: al revés que `flat`.
func ground(view, screen: Vector2) -> Vector2:
	if screen.is_zero_approx():
		return Vector2.ZERO
	var axes := Transform2D(view.flat(Vector2.RIGHT, 0.0), view.flat(Vector2.DOWN, 0.0), Vector2.ZERO)
	return (axes.affine_inverse() * screen).normalized() * screen.length()
