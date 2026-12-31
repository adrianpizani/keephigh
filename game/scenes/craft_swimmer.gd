extends RefCounted

# El kayakista fuera del bote. Flota por su cuenta, aparte del casco, hasta que llega a una
# costa o se queda sin energía. Todavía no hay compañero: el bote aparece junto a él, como
# si se lo hubieran traído. Al dibujo le muestra lo mismo que un casco: lugar, rumbo e
# instancia.
const SPEED := 30.0 # Nadando, respecto del agua. La corriente va a unas 75.
const TURN := 2.2 # Radianes por segundo.
const SHORE := 16.0 # A esta distancia de la orilla, o de una roca de costa, ya hace pie.
const WAIT := Vector2(1.6, 5.0) # Segundos hasta tener el bote: si quedó al lado y como mucho.
const TOW := 160.0 # Unidades por segundo que tarda en llegar el bote.
const OUT_TIME := 3.0 # Sin energía: lo que dura el cartel antes de volver.
const OUT_ENERGY := 0.7 # Con cuánta vuelve.
const EDGE_ANGLE := 0.0
var active := false
var downstream := 0.0
var cross_stream := 0.0
var heading := 0.0
var edge := 0.0
var instance := &"nadando"
var capsize # El del casco del que salió.
var wait := 0.0
var time := 0.0
var spot := Vector3.ZERO # Dónde va a subir de nuevo.


func position(view) -> Vector2:
	return view.river_point(downstream, cross_stream)


# Sale del lado contrario al que cayó el bote.
func leave(view, hull, gap: float) -> void:
	active = true
	time = 0.0
	capsize = hull.capsize
	heading = hull.heading
	instance = &"nadando"
	var at: Vector2 = view.water.wet_point(view, hull.river_near(view, hull.position(view) - hull.starboard() * capsize.side * gap))
	downstream = fposmod(at.x, view.reach_length)
	cross_stream = at.y


func advance(view, hull, delta: float) -> void:
	time += delta
	match capsize.stage:
		&"nadando":
			swim(view, hull, delta)
		&"reagrupando":
			# Mitad de la espera el bote se va de donde estaba; la otra mitad, llega.
			if time > wait * 0.5 and not capsize.righted:
				capsize.righted = true
				hull.downstream = spot.x
				hull.cross_stream = spot.y
				hull.heading = spot.z
			if time > wait:
				hull.place(spot.x, spot.y, spot.z)
		&"afuera":
			if time > OUT_TIME:
				var haven: Vector3 = hull.balance.haven
				hull.balance.energy = OUT_ENERGY
				hull.place(haven.x, haven.y, haven.z)


func swim(view, hull, delta: float) -> void:
	var here := Vector2(downstream, cross_stream)
	var push: Vector2 = hull.orders.swim.limit_length(1.0)
	var next: Vector2 = view.water.drift(view, here, delta, push * SPEED)
	downstream = fposmod(next.x, view.reach_length)
	cross_stream = next.y
	# De espaldas: la cabeza va hacia donde nada; sin nadar, los pies van río abajo.
	var feet: float = (-push).angle() if push.length() > 0.1 else view.kayak_water(here).angle()
	heading = rotate_toward(heading, feet, TURN * delta)
	var held := false
	for hole in view.water.holes:
		held = held or hole.hold(next) > 0.25
	hull.balance.spend((hull.balance.COST_HELD if held else lerpf(hull.balance.COST_FLOAT, hull.balance.COST_SWIM, push.length())) * delta)
	if hull.balance.energy <= 0.0:
		capsize.start(&"afuera")
		time = 0.0
	elif ashore(view):
		spot = landing(view, hull)
		var apart := absf(wrapf(hull.downstream - downstream, -view.reach_length / 2, view.reach_length / 2))
		wait = minf(WAIT.x + apart / TOW, WAIT.y)
		capsize.start(&"reagrupando")
		time = 0.0


func ashore(view) -> bool:
	if minf(cross_stream - view.bank_y_at(downstream, view.FAR_EDGE), view.bank_y_at(downstream, view.NEAR_EDGE) - cross_stream) < SHORE:
		return true
	for rock in view.rocks:
		if rock.rooted == 0 or absf(downstream - rock.at.x) > (rock.radius + SHORE) * 1.6:
			continue
		if rock.contact(position(view) - view.river_point(rock.at.x, rock.at.y))[0] < SHORE * 0.6:
			return true
	return false


# El lugar libre más cercano de esa margen, mejor si el agua está tranquila.
func landing(view, hull) -> Vector3:
	var side := -1.0 if cross_stream - view.bank_y_at(downstream, view.FAR_EDGE) < view.bank_y_at(downstream, view.NEAR_EDGE) - cross_stream else 1.0
	var best := Vector3(downstream, cross_stream, view.bend_angle(downstream))
	var least := INF
	for step in range(-12, 21):
		for out: float in [4.0, 24.0, 48.0]:
			var s := fposmod(downstream + step * 25.0, view.reach_length)
			var y: float = view.bank_y_at(s, view.FAR_EDGE if side < 0.0 else view.NEAR_EDGE) - side * (view.HULL_CLEARANCE + out)
			var angle: float = view.bend_angle(s)
			var worth: float = absf(step) * 25.0 + out + view.kayak_water(Vector2(s, y)).length() * 2.0
			if worth < least and hull.fits(view, s, y, angle):
				least = worth
				best = Vector3(s, y, angle)
	return best


# Cuánto se ve el bote: se apaga donde quedó y aparece donde lo traen.
func boat_seen() -> float:
	if not active or capsize.stage != &"reagrupando":
		return 1.0
	return absf(time / wait * 2.0 - 1.0)
