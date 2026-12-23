extends RefCounted

# Testigos pasivos en coordenadas del río (distancia, desplazamiento lateral).
var buoys := PackedVector2Array()
var elapsed := 0.0
var finished := false
var arrivals := PackedFloat32Array()
const Field := preload("res://scenes/river_current.gd")
enum Case { MAP, BOULDER, REFERENCE, INNER_BEND }
const LABELS := ["Río navegable", "Roca grande", "Referencia", "Bajo interior de curva"]
var kind := Case.MAP
var field: Field
var comparison := Field.new()
var uniform := false
var full_river := true
var start: float
var gate: float
var followed := 1
var residence := PackedFloat32Array()


func release(view) -> void:
	buoys.clear()
	arrivals = PackedFloat32Array([-1, -1, -1])
	residence = PackedFloat32Array([0, 0, 0])
	start = 0.0 if full_river else view.short_release()
	gate = view.REACH_LENGTH if full_river else view.BEND_START + view.ARC
	field = view.water
	if kind != Case.MAP:
		field = comparison
		field.configure(view, [view.boulder] if kind == Case.BOULDER else [],
			view.bends if kind == Case.INNER_BEND else null)
	var left: float = view.bank_y_at(start, view.FAR_EDGE)
	var right: float = view.bank_y_at(start, view.NEAR_EDGE)
	for fraction: float in [0.20, 0.50, 0.80]:
		buoys.append(Vector2(start, lerpf(left, right, fraction)))
	elapsed = 0
	finished = false


func advance(view, dt: float) -> void:
	if finished:
		return
	for i in buoys.size():
		if arrivals[i] >= 0:
			continue
		var p := buoys[i]
		buoys[i] = field.drift(view, p, dt, uniform)
		if not uniform and field.in_return(buoys[i]):
			residence[i] += dt
		else:
			residence[i] = 0.0
		if p.x < gate and buoys[i].x >= gate:
			var crossing := inverse_lerp(p.x, buoys[i].x, gate)
			arrivals[i] = elapsed + dt * crossing
			buoys[i] = p.lerp(buoys[i], crossing)
	elapsed += dt
	finished = arrivals[0] >= 0 and arrivals[1] >= 0 and arrivals[2] >= 0


func velocity(view, p: Vector2) -> Vector2:
	if uniform:
		return view.base_velocity(p.x, p.y)
	return field.velocity(view, p.x, p.y)


func reading(view, i: int) -> String:
	if arrivals[i] >= 0:
		return "%.1f s" % arrivals[i]
	if residence[i] > 3:
		return "en eddy %.0f s" % residence[i]
	if velocity(view, buoys[i]).length_squared() < 1.0:
		return "casi quieta"
	return "en curso"
