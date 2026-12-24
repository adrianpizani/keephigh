@tool
extends RefCounted

# Una zona de agua, no un estado del objeto flotante. Centro y semiejes en
# coordenadas (distancia río abajo, distancia transversal).
var center: Vector2
var axes: Vector2
var strength: float
var orbit_radius := 0.62 # Radio estable como fracción de la elipse.
var spin := 1.0 # +1 baja por el lado +y; -1 refleja la órbita.
var bank_y: Callable
var bank_at_center: float


func _init(at: Vector2, radii: Vector2, relative_speed: float, bank := Callable()) -> void:
	center = at
	axes = radii
	strength = relative_speed
	bank_y = bank
	bank_at_center = bank_y.call(center.x) if bank_y.is_valid() else 0.0


func center_y(s: float) -> float:
	return center.y + (float(bank_y.call(s)) - bank_at_center) if bank_y.is_valid() else center.y


# La elipse vive en distancia a la costa; el campo, el dibujo y los testigos
# usan la misma transformación, incluso si cambia el perfil de la orilla.
func point_at(u: Vector2) -> Vector2:
	var s := center.x + u.x * axes.x
	return Vector2(s, center_y(s) + u.y * axes.y)


func coordinates(p: Vector2) -> Vector2:
	return Vector2(p.x - center.x, p.y - center_y(p.x)) / axes


func contains(p: Vector2) -> bool:
	return coordinates(p).length_squared() < 1.0


func velocity(view, p: Vector2, incoming: Vector2, speed: float) -> Vector2:
	var u := coordinates(p)
	var r := u.length()
	if r >= 1.45:
		return incoming
	# El retorno remonta junto a la margen interior y baja del lado del canal.
	# Estirar el reparo alarga la vuelta, no multiplica la rapidez longitudinal.
	var local := (spin * Vector2(u.y, -u.x) + u * (orbit_radius - r)) * axes * (speed * strength / axes.x)
	local.y += local.x * (center_y(p.x + 0.5) - center_y(p.x - 0.5))
	# En un recodo, los ejes locales giran: proyectar la órbita al mundo antes
	# de mezclarla con la velocidad de la vena (que ya está en el mundo).
	var along: Vector2 = view.river_point(p.x + 0.5, p.y) - view.river_point(p.x - 0.5, p.y)
	var across: Vector2 = view.river_point(p.x, p.y + 0.5) - view.river_point(p.x, p.y - 0.5)
	return (along * local.x + across * local.y).lerp(incoming, smoothstep(0.95, 1.45, r))


# Borde del lado del canal, para dibujarlo; contra la costa no hay línea.
func eddyline(p: Vector2) -> Dictionary:
	var u := coordinates(p)
	var r := u.length()
	if r > 2.0:
		return {}
	var side := spin * u.y
	return {
		"distance": (r - 1.15) * axes.y,
		"strength": smoothstep(0.1, 0.6, side),
		"along": (Vector2(side, -spin * u.x) * axes).normalized(),
	}


func draw(view, origin := Vector2.ZERO) -> void:
	var ring := PackedVector2Array()
	for i in 64:
		var p := point_at(Vector2.from_angle(TAU * i / 64.0))
		ring.append(view.iso(origin + view.river_point(p.x, p.y), 0))
	view.draw_colored_polygon(ring, Color(0.66, 0.84, 0.8, 0.18))
