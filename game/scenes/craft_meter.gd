extends Control

# Lo que hace falta saber del kayakista: energía, para dónde se cae y con qué se salva, el
# roll y qué pasa cuando nada. Sólo lee; las reglas están en `craft_balance.gd`.
const Balance := preload("res://scenes/craft_balance.gd")
const PAPER := Color(0.05, 0.12, 0.14, 0.62)
const INK := Color(0.95, 0.98, 0.97)
const GOOD := Color("#8fd19e")
const WARN := Color("#f0c05a")
const BAD := Color("#e8684a")
const WIDE := 300.0
const SHOW := 0.15 # Desde qué desequilibrio aparece el aviso; la barra está siempre.
const FORESEE := 0.5 # O desde cuánto empuja el agua, aunque el bote todavía no se haya inclinado.
# Donde se apoya sobre la espuma, hacia dónde.
const ON_FOAM := {Balance.PILLOW: "hacia la roca", Balance.HOLE: "río abajo, sobre la espuma"}
const LINGER := 2.5 # Segundos que queda después de salvarse, para poder leerlo.
const FIRM := 1.2 # Segundos que dura un texto antes de cambiar la causa.
var view
var left := 0.0 # Cuánto le queda al aviso.
var side := 0.0 # Lo que dice: para qué lado cae y por qué.
var cause := ""
var read_time := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	var balance = view.hull.balance
	read_time += delta
	left = maxf(0.0, left - delta)
	if view.hull.capsize.stage != &"":
		left = 0.0
	elif falling(balance) != 0.0 and (left <= 0.0 or falling(balance) == side or absf(balance.tilt) > SHOW):
		# Si ya está a la vista, cambia de lado sólo cuando el bote cae de verdad para el otro:
		# en las olas, lo que empuja el agua va y viene. La causa espera a que se lea, salvo que cambie para dónde se apoya.
		if left <= 0.0 or falling(balance) != side or (balance.cause != cause and (read_time > FIRM or ON_FOAM.has(balance.cause) != ON_FOAM.has(cause))):
			side = falling(balance)
			cause = balance.cause
			read_time = 0.0
		left = LINGER
	queue_redraw()


# Para qué lado cae o está por caer: -1, izquierda; 1, derecha; 0, no hay nada que avisar.
func falling(balance) -> float:
	if absf(balance.tilt) > SHOW:
		return signf(balance.tilt)
	return signf(balance.demand) if absf(balance.demand) > FORESEE else 0.0


func _draw() -> void:
	var balance = view.hull.balance
	var energy: float = balance.energy
	var low := size.y - 44.0
	draw_rect(Rect2(28, low - 22, 196, 46), PAPER)
	write("Energía", Vector2(38, low - 5), 14)
	draw_rect(Rect2(38, low + 4, 176, 9), Color(1, 1, 1, 0.16))
	draw_rect(Rect2(38, low + 4, 176 * energy, 9), BAD.lerp(WARN, clampf(energy * 2.0, 0, 1)).lerp(GOOD, clampf(energy * 2.0 - 1.0, 0, 1)))
	match view.hull.capsize.stage:
		&"":
			draw_tilt(balance, minf(1.0, left * 2.0))
		&"volcado":
			draw_roll(balance)
		&"vuelco":
			say(why())
		&"roll_fallido":
			say("Casi. Quedan %d" % balance.attempts if balance.attempts > 0 else "Sin más intentos: afuera del bote")
		&"saliendo":
			say("Soltás el bote")
		&"nadando":
			say("Nadá a la costa con las flechas")
		&"reagrupando":
			say("Llegaste. Tu compañero te trae el bote")
		&"afuera":
			say("Sin energía: te saca el grupo. Volvés al último lugar donde paraste")


# Qué lo volcó y qué lo hubiera salvado. Queda a la vista mientras está boca abajo.
func why() -> String:
	var right: bool = view.hull.capsize.side > 0.0
	if not view.hull.balance.cause:
		return "Volcaste a la %s" % ("derecha" if right else "izquierda")
	var key := "A" if right else "D"
	if ON_FOAM.has(view.hull.balance.cause):
		key += " + F, " + ON_FOAM[view.hull.balance.cause]
	return "Volcaste a la %s: %s. Te salvaba %s" % ["derecha" if right else "izquierda", view.hull.balance.cause, key]


# La barra está siempre, para ver cómo incide cada cosa; `shown` es cuánto se ve el aviso.
func draw_tilt(balance, shown: float) -> void:
	var tilt: float = clampf(balance.tilt, -1.0, 1.0)
	var right := side > 0.0
	var ink := WARN.lerp(BAD, clampf(absf(tilt) * 2.0 - 0.8, 0.0, 1.0))
	var bar := panel(1.0)
	draw_rect(bar, Color(1, 1, 1, 0.16))
	var middle := bar.get_center()
	var end := middle.x + tilt * WIDE * 0.5
	draw_rect(Rect2(minf(middle.x, end), bar.position.y, absf(end - middle.x), bar.size.y), ink)
	draw_rect(Rect2(middle.x - 1, bar.position.y - 4, 2, bar.size.y + 8), INK)
	if shown <= 0.0:
		centered("Inestabilidad", bar.position.y - 11, 13)
		return
	# La tecla que salva, grande y del lado que corresponde: se entiende sin leer.
	var key := Rect2(bar.position.x - 92 if right else bar.end.x + 48, size.y - 86, 44, 50)
	draw_rect(key, Color(ink, shown))
	write("A" if right else "D", key.position + Vector2(12, 37), 30, shown)
	centered("Caés a la %s: %s" % ["derecha" if right else "izquierda", cause], bar.position.y - 30, 15, shown)
	var other := "A" if right else "D"
	if ON_FOAM.has(cause):
		centered("%s + F: apoyo alto %s" % [other, ON_FOAM[cause]], bar.position.y - 11, 13, shown)
	else:
		centered("%s cantea al otro lado  ·  %s + Espacio o F, apoyo" % [other, "D" if right else "A"], bar.position.y - 11, 13, shown)


func draw_roll(balance) -> void:
	var bar := panel(1.0)
	say(why(), 116)
	var middle := bar.get_center()
	var good: float = balance.roll_margin(view, view.hull) * WIDE * 0.5
	draw_rect(bar, Color(1, 1, 1, 0.16))
	draw_rect(Rect2(middle.x - good, bar.position.y, good * 2.0, bar.size.y), GOOD)
	draw_rect(Rect2(middle.x + balance.swing_at() * WIDE * 0.5 - 2, bar.position.y - 5, 4, bar.size.y + 10), INK)
	centered("Roll: Espacio cuando la marca pasa por el verde", bar.position.y - 30, 15)
	centered("Intentos: %d  ·  M suelta el bote" % balance.attempts, bar.position.y - 11, 13)


# El recuadro del medio, abajo. Devuelve dónde va la barra.
func panel(seen: float) -> Rect2:
	var middle := size.x * 0.5
	draw_rect(Rect2(middle - WIDE * 0.5 - 40, size.y - 98, WIDE + 80, 74), Color(PAPER, PAPER.a * seen))
	return Rect2(middle - WIDE * 0.5, size.y - 48, WIDE, 10)


func say(text: String, up := 24.0) -> void:
	var wide := get_theme_default_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 40
	draw_rect(Rect2(size.x * 0.5 - wide * 0.5, size.y - up - 44, wide, 36), PAPER)
	centered(text, size.y - up - 20, 16)


func centered(text: String, y: float, points: int, seen := 1.0) -> void:
	var wide := get_theme_default_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x
	write(text, Vector2(size.x * 0.5 - wide * 0.5, y), points, seen)


func write(text: String, at: Vector2, points: int, seen := 1.0) -> void:
	draw_string(get_theme_default_font(), at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, points, Color(INK, seen))
