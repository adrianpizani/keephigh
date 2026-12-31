extends RefCounted

# Del desequilibrio al nado: en qué momento está el kayak y cuánto giró sobre sí mismo.
# En el río lo disparan las reglas de `craft_balance.gd`; en el estudio, las teclas de `press`.
# Segundos de cada momento y cuál sigue. Sin tiempo, espera.
const STAGES := {
	&"desequilibrio": [3.0, &"vuelco"],
	&"vuelco": [1.15, &"volcado"],
	&"volcado": [0.0, &""],
	&"roll": [2.3, &""],
	&"roll_fallido": [2.2, &"volcado"],
	&"saliendo": [1.25, &"nadando"],
	&"nadando": [0.0, &""],
	&"reagrupando": [0.0, &""], # En la costa, esperando el bote.
	&"afuera": [0.0, &""], # Sin energía: lo sacó el grupo.
}
# Giro del casco en cada momento: de 0 a 1 y grados. Las animaciones están hechas con estas
# mismas curvas: si cambian, hay que rehacerlas para que la pala siga tocando el agua.
const FALL: Array[Vector2] = [Vector2(0, 0), Vector2(0.2, 14), Vector2(0.4, 45), Vector2(0.6, 100), Vector2(0.8, 158), Vector2(1, 180)]
const ROLL: Array[Vector2] = [Vector2(0, 0), Vector2(0.12, 3), Vector2(0.32, 12), Vector2(0.5, 60), Vector2(0.62, 118), Vector2(0.75, 158), Vector2(0.88, 174), Vector2(1, 180)]
const MISS: Array[Vector2] = [Vector2(0, 0), Vector2(0.12, 3), Vector2(0.3, 12), Vector2(0.45, 55), Vector2(0.58, 88), Vector2(0.68, 80), Vector2(0.82, 30), Vector2(1, 0)]
const SWIMMING: Array[StringName] = [&"nadando", &"reagrupando", &"afuera"]
const SWAY := 2.0 # Segundos de un bamboleo.
var stage := &"" # Vacío: navegando.
var side := 1.0 # Hacia dónde cae: -1, izquierda; 1, derecha. El roll sale por el otro lado.
var time := 0.0
var phase := 0.0 # Lo mismo, en radianes: marca el ritmo de la animación.
var heel := 0.0 # Giro del casco, en radianes; positivo, baja el lado derecho.
var righted := false # Le trajeron el bote, ya derecho.
var apart := 0.0 # 0, en el bote; 1, nadando al lado.


func start(next: StringName) -> void:
	stage = next
	time = 0.0
	phase = 0.0
	righted = false
	if stage == &"":
		heel = 0.0
		apart = 0.0


# Se da vuelta desde la inclinación que ya tenía.
func fall(towards: float) -> void:
	var from := absf(rad_to_deg(heel))
	side = towards
	start(&"vuelco")
	while turned(FALL, time / STAGES[stage][0]) < from:
		time += 0.02


# Navegando: cuánto se inclina por el desequilibrio, y la pose que lo acompaña. De -1 a 1.
func sway(tilt: float, most: float) -> void:
	heel = clampf(tilt, -1.0, 1.0) * most
	phase = fposmod(asin(clampf(tilt, -1.0, 1.0)), TAU)


# Teclas de prueba: V avanza (desequilibrio, roll, volver a subir), B falla el roll y M suelta el bote.
func press(key: Key) -> bool:
	if key == KEY_V and stage == &"":
		side = -side
		start(&"desequilibrio")
	elif key == KEY_V and stage == &"volcado":
		start(&"roll")
	elif key == KEY_V and stage == &"nadando":
		start(&"")
	elif key == KEY_B and stage == &"volcado":
		start(&"roll_fallido")
	elif key == KEY_M and stage == &"volcado":
		start(&"saliendo")
	else:
		return key in [KEY_V, KEY_B, KEY_M]
	return true


func advance(delta: float) -> void:
	if stage == &"":
		return
	time += delta
	var lasts: float = STAGES[stage][0]
	if lasts > 0.0 and time >= lasts:
		start(STAGES[stage][1])
	var t := time / lasts if lasts > 0.0 else 0.0
	phase = minf(t, 0.9999) * TAU
	match stage:
		&"desequilibrio":
			# Cada vaivén es más grande que el anterior; termina derecho, cayendo hacia `side`.
			phase = fposmod(time / SWAY, 1.0) * TAU
			heel = deg_to_rad(lerpf(7.0, 24.0, t)) * sin(phase) * smoothstep(1.0, 0.92, t)
		&"vuelco":
			heel = side * deg_to_rad(turned(FALL, t))
		&"volcado", &"saliendo", &"nadando", &"reagrupando", &"afuera":
			heel = 0.0 if righted else side * PI
		&"roll":
			heel = side * (PI + deg_to_rad(turned(ROLL, t)))
		&"roll_fallido":
			heel = side * (PI + deg_to_rad(turned(MISS, t)))
	apart = smoothstep(0.15, 1.0, t) if stage == &"saliendo" else float(stage in SWIMMING)


# Qué se ve: el momento y, si tiene, el lado.
func instance() -> StringName:
	match stage:
		&"vuelco":
			return &"vuelco_derecha" if side > 0.0 else &"vuelco_izquierda"
		&"roll", &"roll_fallido":
			return StringName(stage + ("_izquierda" if side > 0.0 else "_derecha"))
		&"reagrupando", &"afuera":
			return &"nadando"
	return stage


# Si una instancia es de las de acá.
static func owns(name: StringName) -> bool:
	return STAGES.keys().any(func(stage_name): return name.begins_with(stage_name))


# Curva suave por los puntos, sin pasarse de los extremos.
static func turned(points: Array[Vector2], t: float) -> float:
	var i := 0
	while i < points.size() - 2 and points[i + 1].x <= t:
		i += 1
	var a := points[i]
	var b := points[i + 1]
	var from := Vector2.ZERO if i == 0 else points[i + 1] - points[i - 1]
	var to := Vector2.ZERO if i + 2 == points.size() else points[i + 2] - points[i]
	var wide := b.x - a.x
	var w := (t - a.x) / wide
	var m0 := from.y / from.x * wide if from.x > 0.0 else 0.0
	var m1 := to.y / to.x * wide if to.x > 0.0 else 0.0
	return a.y * (2 * w * w * w - 3 * w * w + 1) + m0 * (w * w * w - 2 * w * w + w) + b.y * (3 * w * w - 2 * w * w * w) + m1 * (w * w * w - w * w)
