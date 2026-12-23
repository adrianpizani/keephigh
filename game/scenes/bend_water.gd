extends RefCounted

# Dos terrazas elegidas en este mapa. La profundidad delimita cada bajo;
# por sí sola no dice si está abrigado ni si hay retorno.
const Eddy := preload("res://scenes/river_eddy.gd")
const QUIET_RATIO := 0.045
var eddy: Eddy


func _init(view) -> void:
	var s: float = view.BEND_START + 0.47 * view.ARC
	var bank: Callable = view.bank_y_at.bind(view.FAR_EDGE)
	# Cabe el casco en la órbita sin apoyarse en la orilla.
	eddy = Eddy.new(Vector2(s, float(bank.call(s)) + 70),
		Vector2(0.44 * view.ARC, 43), 0.16, bank)
	eddy.orbit_radius = 0.42 # El núcleo queda entre las rocas de ambos extremos.


func velocity(view, p: Vector2, incoming: Vector2, speed: float) -> Vector2:
	var left_bend: bool = p.x < view.RIGHT_START
	var start: float = view.BEND_START if left_bend else view.RIGHT_START
	var t: float = (p.x - start) / view.ARC
	var flow := incoming
	if t > 0 and t < 1:
		var left: float = view.bank_y_at(p.x, view.FAR_EDGE)
		var right: float = view.bank_y_at(p.x, view.NEAR_EDGE)
		var band: Vector2 = view.Bed.deep_band(view, p.x, left, right)
		var width: float = view.Bed.MID_START * (band.x - left if left_bend else right - band.y)
		var from_bank := p.y - left if left_bend else right - p.y
		var cover := 1.0 - smoothstep(0.55, 1.0, from_bank / width)
		cover *= smoothstep(0, 0.2, t) * (1.0 - smoothstep(0.82, 1.0, t))
		# En el reparo, la deriva débil sigue la costa, no el vector de la
		# vena que podría volver a mandar un objeto hacia el centro.
		flow = incoming.lerp(view.base_velocity(p.x, p.y).normalized() * speed * QUIET_RATIO, cover)
	if left_bend and absf(p.x - eddy.center.x) < eddy.axes.x * 1.45:
		flow = eddy.velocity(view, p, flow, speed)
	return flow
