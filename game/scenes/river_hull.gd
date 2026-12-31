extends RefCounted

# Estado y reglas de un casco alargado. El mapa aporta agua, orillas y rocas;
# el dibujo sólo lee la pose. Quien lo maneja deja lo que pide en `orders`.
const Orders := preload("res://scenes/craft_orders.gd")
var orders := Orders.new()
const Capsize := preload("res://scenes/craft_capsize.gd")
var capsize := Capsize.new()
var capsize_phase: float:
	get:
		return capsize.phase
const Balance := preload("res://scenes/craft_balance.gd")
var balance := Balance.new()
const Swimmer := preload("res://scenes/craft_swimmer.gd")
var swimmer := Swimmer.new()
const SWIM_GAP := 23.0 # A qué distancia del bote aparece al salir.
var touching := false # Contra una roca, en este paso.
var water_now := Vector2.ZERO # La corriente que lo llevó en este paso.
var water_arriving := Vector2.ZERO # Y la que venía, antes de que una roca la desviara.
var downstream := 0.0
var cross_stream := 0.0
var heading := 0.0
var paddle_velocity := Vector2.ZERO
var settle_hold := 0.0
var paddle_time := 0.0
var turn_rate := 0.0
# Giro que impone el agua, aparte del que pide el jugador.
var water_spin := 0.0
var water_turned := 0.0 # Lo que ya giró en este cruce.
var foam_hold := 0.0 # Cuánto lo frena la espuma de una ola.
var cushion := Vector2.ZERO # Almohada bajo el casco: hacia dónde rebota y cuánta, de 0 a 1.
var slide := Vector2.ZERO # Velocidad que le dan las olas, aparte del agua y de la remada.
# Canteo: cuánto se inclina el casco, de -1 (izquierda) a 1 (derecha). Lo que ayuda está en `craft_balance.gd`.
var edge := 0.0
# Pose visual de las piezas. El dibujo las lee; más adelante el movimiento las escribe.
var torso_yaw := 0.0
var torso_lean := 0.0
var arm_left := 0.15
var arm_right := -0.15
var paddle_angle := 1.15
var head_yaw := 0.0
var stroke_phase := 0.0
var stroke_blend := 0.0
var stroke_side := 1.0
# Situación del personaje. craft_animations.gd dice qué se ve en cada una.
var instance := &"deriva"
const EDGE_ANGLE := deg_to_rad(25.0) # Inclinación con el canteo a fondo.
const EDGE_TIME := 0.16 # Segundos que tarda en acomodarse.
const SETTLE_HOLD := 0.8
const TURN_ACCEL := 5.2
# Cuánto gira según el canto: sin cantear, hacia adentro del giro y hacia afuera.
const TURN_FLAT := 0.88
const TURN_CARVED := 1.2
const TURN_CROSSED := 0.7
const TURN_COAST := 2.6
const TURN_SETTLED := 0.04
# Con la corriente de costado: cuánto pierde el giro hacia río arriba y cuánto
# gana el giro hacia río abajo.
const TURN_AGAINST := 0.75
const TURN_WITH := 0.35
const INERTIA_TIME := 1.0
const PEAK_END := 4.5
const CRUISE_POWER := 0.7
const ALIGN_RATE := 0.42
# Diferencia lateral entre el agua de proa y la de popa que el casco no acusa:
# los escalones de profundidad no deben torcer el rumbo.
const SHEAR_CALM := 12.0
# Fuerza del giro (1.0: como dos boyas puestas en las puntas) y cuánto premia
# salir con poco ángulo. Subir el segundo suaviza los 45° sin tocar los 90°.
const SHEAR_GRIP := 2.2
const SHEAR_ANGLE := 2.0
const SHEAR_TIME := 0.18
const BOW := 36.0
const STERN := 32.0
const TIP_RADIUS := 11.0
# Franja antes del límite de la costa donde el casco pierde el avance hacia ella.
const SHORE_BRAKE := 14.0
# Las olas: cuánto tira la gravedad cuesta abajo y en cuánto tiempo el agua se come esa
# velocidad. 245 sería el peso entero, y a esta corriente ninguna ola se pasaría.
const WAVE_PULL := 165.0
const WAVE_TIME := 0.9
const HALF_BEAM := 11.0
# La almohada: con qué parte de la corriente empuja para atrás a un casco que la toma entera.
const CUSHION_PUSH := 1.0
const CUSHION_TIME := 0.15
const FOAM_GRIP := 1.25 # Cuánta corriente le saca la rompiente: arriba de 1, lo empuja apenas río arriba.
const FOAM_PADDLE := 0.7 # Cuánta remada.
const FOAM_TIME := Vector2(0.1, 0.5) # Entra de golpe y se recupera de a poco.
const SHORE_TOUCH := 0.2 # Parte del avance que conserva, para llegar a tocarla.


func position(view) -> Vector2:
	return view.river_point(downstream, cross_stream)


# Hacia la derecha del bote. `orthogonal()` da la izquierda: la y crece hacia abajo.
func starboard() -> Vector2:
	return Vector2.DOWN.rotated(heading)


func place(along: float, across: float, angle: float) -> void:
	downstream = along
	cross_stream = across
	heading = angle
	paddle_velocity = Vector2.ZERO
	settle_hold = 0.0
	paddle_time = 0.0
	turn_rate = 0.0
	water_spin = 0.0
	water_turned = 0.0
	foam_hold = 0.0
	slide = Vector2.ZERO
	edge = 0.0
	capsize.start(&"")
	swimmer.active = false
	balance.settle()
	balance.haven = Vector3(along, across, angle) # Si queda afuera, vuelve acá.
	stroke_phase = 0.0
	stroke_blend = 0.0
	stroke_side = 1.0
	torso_yaw = 0.0
	torso_lean = 0.0
	paddle_angle = 1.15


func advance(view, delta: float) -> void:
	var last_pose := Vector3(downstream, cross_stream, heading)
	var start := position(view)
	keep_upright(view, delta)
	if swimmer.active:
		swimmer.advance(view, self, delta)
		if capsize.stage in [&"", &"reagrupando"]: # Al bote lo trae el compañero.
			return
	lose_balance(delta)
	steer(view, delta)
	lean(delta)
	var paddling := orders.paddle and not bracing() # La pala está en el agua, apoyada.
	# Tras corregir, el rumbo queda un instante; después la corriente alinea despacio.
	if paddling or steering() or absf(turn_rate) > TURN_SETTLED:
		settle_hold = SETTLE_HOLD
		shear_turn(view, delta)
	elif settle_hold > 0.0:
		settle_hold = maxf(0.0, settle_hold - delta)
		shear_turn(view, delta)
	else:
		# Sin gobierno mandan el pliegue y la alineación, con esa misma agua.
		water_spin = 0.0
		water_turned = 0.0
		if not fold_on_hold(view, delta):
			align_to_flow(view, delta)
	pose_paddler(delta, paddling)
	drive(view, delta, paddling)
	drift(view, delta)
	cross_wakes(view, last_pose)
	keep_in_channel(view)
	resolve_rocks(view, last_pose)
	if capsize.stage == &"":
		heading = wrapf(heading + balance.hole_turn(view, self, delta), -PI, PI)
		balance.advance(view, self, water_arriving if touching else water_now, own_motion(view, start, delta), delta)
	else:
		balance.fresh = true


# A qué velocidad se movió sin contar lo que hacen la remada y las olas.
func own_motion(view, start: Vector2, delta: float) -> Vector2:
	var moved := (position(view) - start) / delta
	if moved.length() > 1000.0: # Pasó de una vuelta del río a la siguiente.
		return water_now
	return moved - paddle_velocity * (1.0 - FOAM_PADDLE * foam_hold) - slide


# Del desequilibrio al vuelco, y de ahí al roll o al agua.
func keep_upright(view, delta: float) -> void:
	match capsize.stage:
		&"":
			if absf(balance.tilt) >= 1.0:
				tip_over(signf(balance.tilt))
			else:
				capsize.sway(balance.tilt, deg_to_rad(balance.HEEL))
		&"volcado":
			var next := balance.under(view, self, delta)
			if next:
				capsize.start(next)
		&"roll", &"saliendo":
			# Lo que sigue lo decide el tiempo de la animación (`STAGES`).
			if capsize.time + delta >= capsize.STAGES[capsize.stage][0]:
				if capsize.stage == &"roll":
					balance.settle()
				else:
					capsize.start(&"nadando")
					swimmer.leave(view, self, SWIM_GAP)


func tip_over(side: float) -> void:
	balance.attempts = balance.ATTEMPTS
	balance.swing = 0.0
	capsize.fall(side)


# Si el casco entra en un lugar sin tocar ninguna roca.
func fits(view, along: float, across: float, angle: float) -> bool:
	for rock in view.rocks:
		if absf(along - rock.at.x) > (rock.radius + 45) * 1.6:
			continue
		if not rock.separation(view.river_point(rock.at.x, rock.at.y), view.river_point(along, across), angle).is_zero_approx():
			return false
	return true



func lose_balance(delta: float) -> void:
	capsize.advance(delta)
	if capsize.stage != &"":
		orders.clear()


func lean(delta: float) -> void:
	edge = lerpf(edge, clampf(orders.edge, -1.0, 1.0), 1.0 - exp(-delta / EDGE_TIME))


# Apoyar es siempre hacia un lado: el que se está canteando.
func bracing() -> bool:
	return (orders.brace or orders.high_brace) and not is_zero_approx(orders.edge)


# Con la pala apoyada no se gira: está sosteniendo el bote (Adrian).
func steering() -> bool:
	return orders.steering() and not bracing()


# Llevar la proa hacia río arriba cuesta; dejarla caer río abajo, ayuda. El lado
# difícil se invierte cuando la proa pasa justo por río arriba o por río abajo:
# ahí la corriente empieza a pegar en el otro costado. En agua quieta no cambia.
# Más adelante la turbulencia también sube esta dificultad.
func turn_difficulty(view, direction: float) -> float:
	if is_zero_approx(direction) or not view.has_method("kayak_water"):
		return 1.0 # El estudio no tiene corriente.
	var flow: Vector2 = view.kayak_water(Vector2(downstream, cross_stream))
	var strength: float = minf(flow.length() / view.current_speed, 1.2)
	var side: float = sin(heading - flow.angle())
	# Exponente bajo: la resistencia se mantiene pareja hasta cerca de la inversión.
	var against: float = signf(direction) * signf(side) * pow(absf(side), 0.25) * strength
	return 1.0 / (1.0 - against * (TURN_AGAINST if against > 0.0 else TURN_WITH))


# El giro no se detiene al soltar: sigue un poco, se pasa y cuesta enderezarlo.
func steer(view, delta: float) -> void:
	var steering := orders.turn() if steering() else 0.0
	var difficulty: float = turn_difficulty(view, turn_rate if is_zero_approx(steering) else steering)
	var carving := edge * signf(steering)
	var grip := lerpf(TURN_FLAT, TURN_CARVED if carving > 0.0 else TURN_CROSSED, absf(carving))
	var max_rate: float = deg_to_rad(view.turn_degrees_per_second) * grip / difficulty
	if is_zero_approx(steering):
		# Al soltar, la corriente frena antes el giro que iba contra ella.
		turn_rate = move_toward(turn_rate, 0.0, TURN_COAST * difficulty * delta)
	else:
		turn_rate = move_toward(turn_rate, steering * max_rate, (TURN_ACCEL * grip / difficulty) * delta)
	heading = wrapf(heading + turn_rate * delta, -PI, PI)


# De costado el casco ofrece el flanco: la corriente lo gira hacia el
# alineamiento más cercano, proa o popa a favor del flujo local.
func align_to_flow(view, delta: float) -> void:
	var flow: Vector2 = view.kayak_water(Vector2(downstream, cross_stream))
	var speed := flow.length()
	if speed < 2.0:
		return
	var diff := wrapf(heading - flow.angle(), -PI, PI)
	var error := diff
	if absf(diff) > PI * 0.5:
		error = diff - signf(diff) * PI
	var exposure := absf(sin(diff))
	var rate: float = ALIGN_RATE * (speed / view.current_speed) * (0.35 + 0.65 * exposure)
	heading = wrapf(heading - error * (1.0 - exp(-rate * delta)), -PI, PI)


# Cada punta siente su propia agua, también al remar. Al cruzar una eddyline una
# va con la corriente y la otra con el retorno, y el casco gira. Cuánto depende
# del ángulo con que el jugador ataca la línea: a 90° es máximo, a 45° bastante
# menos y casi alineado apenas se nota. Lo que ya torció el agua no cuenta para
# ese ángulo; si contara, una salida suave terminaría girando como una brusca.
func shear_turn(view, delta: float) -> void:
	var bow_at: Vector2 = river_near(view, end_world(view, BOW))
	var stern_at: Vector2 = river_near(view, end_world(view, -STERN))
	var shear: Vector2 = view.kayak_water(bow_at) - view.kayak_water(stern_at)
	var strength := shear.length()
	# Sólo una eddyline separa un punto retenido de otro libre. Donde la vena
	# cambia de rumbo también hay diferencia, pero ahí el casco no se tuerce.
	var line: float = absf(view.water.retention(view, bow_at) - view.water.retention(view, stern_at))
	var target := 0.0
	if strength <= SHEAR_CALM or line < 0.05:
		water_turned = 0.0
	else:
		var lateral: float = Vector2.from_angle(heading).cross(shear)
		var attack: float = absf(Vector2.from_angle(heading - water_turned).cross(shear)) / strength
		var push: float = maxf(0.0, absf(lateral) - SHEAR_CALM) / (BOW + STERN)
		target = signf(lateral) * push * SHEAR_GRIP * pow(attack, SHEAR_ANGLE) * minf(1.0, line * 2.0)
	water_spin = lerpf(water_spin, target, 1.0 - exp(-delta / SHEAR_TIME))
	water_turned += water_spin * delta
	heading = wrapf(heading + water_spin * delta, -PI, PI)


func end_world(view, along: float) -> Vector2:
	var offset: Vector2 = Vector2.from_angle(heading) * along
	return position(view) + offset


# Pasa un punto del mundo a coordenadas del río, cerca de la pose actual.
func river_near(view, world: Vector2) -> Vector2:
	var origin: Vector2 = position(view)
	var along: Vector2 = (view.river_point(downstream + 1.0, cross_stream) - view.river_point(downstream - 1.0, cross_stream)) * 0.5
	var across: Vector2 = (view.river_point(downstream, cross_stream + 1.0) - view.river_point(downstream, cross_stream - 1.0)) * 0.5
	var delta_world: Vector2 = world - origin
	var det: float = along.x * across.y - across.x * along.y
	if absf(det) < 0.0001:
		return Vector2(downstream, cross_stream)
	var ds: float = (delta_world.x * across.y - across.x * delta_world.y) / det
	var dy: float = (along.x * delta_world.y - delta_world.x * along.y) / det
	return Vector2(downstream + ds, cross_stream + dy)


func place_world(view, world: Vector2) -> void:
	var river: Vector2 = river_near(view, world)
	downstream = fposmod(river.x, view.reach_length)
	cross_stream = river.y


func rock_hold(view, world: Vector2) -> float:
	var hold := 0.0
	for rock in view.rocks:
		var center: Vector2 = view.river_point(rock.at.x, rock.at.y)
		var gap: float = float(rock.contact(world - center)[0]) - TIP_RADIUS
		hold = maxf(hold, 1.0 - smoothstep(0.0, 5.0, gap))
	return hold


func shore_hold(view, world: Vector2) -> float:
	var river: Vector2 = river_near(view, world)
	var left: float = view.bank_y_at(river.x, view.FAR_EDGE)
	var right: float = view.bank_y_at(river.x, view.NEAR_EDGE)
	var clearance: float = minf(river.y - left, right - river.y)
	# La punta retiene cuando llega cerca de la orilla; el costado paralelo queda más lejos.
	return 1.0 - smoothstep(4.0, 14.0, clearance)


func end_hold(view, world: Vector2) -> Vector2:
	var river: Vector2 = river_near(view, world)
	var water_hold: float = view.water.retention(view, river)
	var contact: float = maxf(rock_hold(view, world), shore_hold(view, world))
	return Vector2(maxf(water_hold, contact), contact)


# Si una punta queda sujeta por eddy, estela, roca o costa, la corriente
# arrastra la otra y el casco gira alrededor de la punta retenida.
func fold_on_hold(view, delta: float) -> bool:
	var bow: Vector2 = end_world(view, BOW)
	var stern: Vector2 = end_world(view, -STERN)
	var bow_hold: Vector2 = end_hold(view, bow)
	var stern_hold: Vector2 = end_hold(view, stern)
	var difference: float = bow_hold.x - stern_hold.x
	if absf(difference) < 0.28:
		return false
	var bow_held: bool = difference > 0.0
	var held: Vector2 = bow if bow_held else stern
	var free: Vector2 = stern if bow_held else bow
	var held_info: Vector2 = bow_hold if bow_held else stern_hold
	var flow_free: Vector2 = view.kayak_water(river_near(view, free))
	var flow_held: Vector2 = view.kayak_water(river_near(view, held))
	if flow_free.length() < 2.0 and flow_held.length() < 2.0:
		return false
	# El contacto clava la punta; el agua retenida todavía la deja derivar con su flujo.
	var held_motion: Vector2 = Vector2.ZERO if held_info.y >= 0.35 else flow_held
	var carried: Vector2 = free + (flow_free - held_motion) * delta
	var target: float = (held - carried).angle() if bow_held else (carried - held).angle()
	var amount: float = clampf(absf(difference), 0.0, 1.0)
	heading = wrapf(heading + wrapf(target - heading, -PI, PI) * amount, -PI, PI)
	var dir: Vector2 = Vector2.from_angle(heading)
	var center: Vector2 = held - dir * BOW if bow_held else held + dir * STERN
	place_world(view, center)
	return true


# La remada sostenida vence la inercia, llega a un pico y después baja a un crucero.
func stroke_power(held: float) -> float:
	if held < INERTIA_TIME:
		return lerpf(0.16, 0.52, held / INERTIA_TIME)
	if held < PEAK_END:
		return lerpf(0.52, 1.0, smoothstep(INERTIA_TIME, 2.8, held))
	return lerpf(1.0, CRUISE_POWER, smoothstep(PEAK_END, PEAK_END + 1.3, held))


# Apoyar gana sobre remar, y remar sobre girar. El barrido sigue mientras el casco conserva el giro.
func current_instance(paddling: bool) -> StringName:
	if capsize.stage != &"":
		return capsize.instance()
	if bracing():
		if orders.high_brace:
			return &"apoyo_alto_derecha" if orders.edge > 0.0 else &"apoyo_alto_izquierda"
		return &"apoyo_derecha" if orders.edge > 0.0 else &"apoyo_izquierda"
	if absf(balance.tilt) > balance.WOBBLE:
		return &"desequilibrio"
	if paddling:
		return &"remando"
	var turning := orders.turn()
	if is_zero_approx(turning) and absf(turn_rate) > TURN_SETTLED:
		turning = turn_rate
	if is_zero_approx(turning):
		return &"deriva"
	return &"girando_derecha" if turning > 0.0 else &"girando_izquierda"


func pose_paddler(delta: float, paddling: bool) -> void:
	instance = current_instance(paddling)
	# La palada alterna de lado. El ritmo sigue la potencia: arranque lento, pico y crucero.
	if paddling:
		stroke_blend = move_toward(stroke_blend, 1.0, delta * 5.5)
		var rate: float = 3.6 + 2.4 * stroke_power(paddle_time)
		stroke_phase = fposmod(stroke_phase + delta * rate, TAU)
	else:
		stroke_blend = move_toward(stroke_blend, 0.0, delta * 3.4)
	stroke_side = 1.0 if stroke_phase < PI else -1.0
	var swing: float = sin(stroke_phase)
	var target_angle: float = 1.15 + swing * 0.48 * stroke_blend
	var target_yaw: float = swing * 0.32 * stroke_blend
	var target_lean: float = (0.08 + 0.06 * absf(swing)) * stroke_blend
	var follow: float = 1.0 - exp(-10.0 * delta)
	paddle_angle = lerpf(paddle_angle, target_angle, follow)
	torso_yaw = lerpf(torso_yaw, target_yaw, follow)
	torso_lean = lerpf(torso_lean, target_lean, follow)
	arm_left = lerpf(arm_left, 0.18 + swing * 0.35 * stroke_blend, follow)
	arm_right = lerpf(arm_right, -0.18 - swing * 0.35 * stroke_blend, follow)
	head_yaw = lerpf(head_yaw, torso_yaw * 0.25, follow)


func drive(view, delta: float, paddling: bool) -> void:
	if paddling:
		paddle_time += delta
	else:
		paddle_time = 0.0
	var power: float = stroke_power(paddle_time) if paddling else 0.0
	var accel := 140.0
	if paddling and paddle_time < INERTIA_TIME:
		accel = 38.0
	elif paddling and paddle_time >= PEAK_END:
		accel = 72.0
	var target: Vector2 = Vector2.from_angle(heading) * view.paddle_speed * power if paddling else Vector2.ZERO
	paddle_velocity = paddle_velocity.move_toward(target, (accel if paddling else 85.0) * delta)


# La espuma de una ola que rompe rueda río arriba y tiene poca agua: el casco pierde lo
# que lo lleva y la pala agarra menos. Cuenta cuánto casco hay adentro, de proa a popa.
func foam_brake(view, delta: float) -> float:
	var inside := 0.0
	for along: float in [BOW, BOW * 0.5, 0.0, -STERN * 0.5, -STERN]:
		var at := river_near(view, end_world(view, along))
		inside += view.slope.foam(fposmod(at.x, view.reach_length), at.y) / 5.0
	var target := minf(1.0, inside * 3.0)
	foam_hold = lerpf(foam_hold, target, 1.0 - exp(-delta / (FOAM_TIME.x if target > foam_hold else FOAM_TIME.y)))
	return foam_hold


# El agua amontonada contra una roca ancha se siente en todo el casco: de punta entra una
# parte; de costado, entero.
func feel_cushion(view, delta: float) -> void:
	var felt := Vector2.ZERO
	if view.water.pillow_near(downstream, BOW):
		for along: float in [BOW, 0.0, -STERN]:
			var at := river_near(view, end_world(view, along))
			view.water.velocity(view, at.x, at.y)
			felt += view.water.bounce
	cushion = cushion.lerp(felt.limit_length(1.0), 1.0 - exp(-delta / CUSHION_TIME))


# Subir una ola cuesta y bajarla acelera. Tira hacia donde baja el agua bajo el casco: a
# lo largo cuenta la diferencia entre proa y popa; de costado, entre un lado y el otro.
func ride_waves(view, delta: float) -> void:
	var ahead := Vector2.from_angle(heading)
	var beside := ahead.orthogonal()
	var climb := (wave_at(view, ahead * BOW) - wave_at(view, -ahead * STERN)) / (BOW + STERN)
	var tilt := (wave_at(view, beside * HALF_BEAM) - wave_at(view, -beside * HALF_BEAM)) / (HALF_BEAM * 2.0)
	slide -= (ahead * climb + beside * tilt) * WAVE_PULL * delta
	slide *= exp(-delta / WAVE_TIME)


func wave_at(view, offset: Vector2) -> float:
	var at := river_near(view, position(view) + offset)
	return view.slope.wave(fposmod(at.x, view.reach_length), at.y)


func drift(view, delta: float) -> void:
	ride_waves(view, delta)
	feel_cushion(view, delta)
	var here := Vector2(downstream, cross_stream)
	var held := foam_brake(view, delta)
	var water: Vector2 = view.water.velocity(view, here.x, here.y)
	water_now = water
	water_arriving = view.water.arriving
	var next: Vector2 = view.water.step(view, here, delta, paddle_velocity * (1.0 - FOAM_PADDLE * held) + slide - water * FOAM_GRIP * held + cushion * view.current_speed * CUSHION_PUSH)
	next.y += shore_brake(view, here, next)
	downstream = fposmod(next.x, view.reach_length)
	cross_stream = next.y


# La costa frena de a poco sólo lo que acerca el casco a ella; alejarse o ir
# paralelo no cuesta nada. keep_in_channel queda como último límite.
func shore_brake(view, here: Vector2, next: Vector2) -> float:
	var push := 0.0
	for side: float in [-1.0, 1.0]:
		var edge: Array = view.FAR_EDGE if side < 0.0 else view.NEAR_EDGE
		var gap: float = side * (view.bank_y_at(here.x, edge) - here.y) - view.HULL_CLEARANCE
		var next_gap: float = side * (view.bank_y_at(next.x, edge) - next.y) - view.HULL_CLEARANCE
		var closing := gap - next_gap
		if closing > 0.0 and gap < SHORE_BRAKE:
			push -= side * closing * (1.0 - clampf(gap / SHORE_BRAKE, SHORE_TOUCH, 1.0))
	return push


func cross_wakes(view, last_pose: Vector3) -> void:
	var drag := 0.0
	for rock in view.rocks:
		# Ninguna estela cruza la costura del tramo repetido.
		if absf(downstream - last_pose.x) > view.reach_length / 2:
			break
		var crossing: float = rock.entry_drag(Vector2(last_pose.x, last_pose.y), Vector2(downstream, cross_stream))
		if absf(crossing) > absf(drag):
			drag = crossing
	cross_stream += drag


func keep_in_channel(view) -> void:
	var lateral := cross_stream
	cross_stream = clampf(lateral, view.bank_y_at(downstream, view.FAR_EDGE) + view.HULL_CLEARANCE,
		view.bank_y_at(downstream, view.NEAR_EDGE) - view.HULL_CLEARANCE)
	if not is_equal_approx(lateral, cross_stream):
		paddle_velocity = paddle_velocity.slide(Vector2.from_angle(view.bend_angle(downstream) + PI / 2))
		slide = slide.slide(Vector2.from_angle(view.bend_angle(downstream) + PI / 2))


func resolve_rocks(view, last_pose: Vector3) -> void:
	touching = false
	for rock in view.rocks:
		if absf(downstream - rock.at.x) > (rock.radius + 45) * 1.6:
			continue
		var correction: Vector2 = rock.separation(view.river_point(rock.at.x, rock.at.y), position(view), heading)
		if correction.is_zero_approx():
			continue
		touching = true
		var corrected := position(view) + correction
		# La sección del cauce cuya normal pasa por el punto corregido.
		for iteration in 8:
			var tangent := Vector2.from_angle(view.bend_angle(downstream))
			var residual: Vector2 = corrected - view.river_point(downstream, 0)
			cross_stream = residual.dot(Vector2(-tangent.y, tangent.x))
			var advance_along := residual.dot(tangent)
			if absf(advance_along) < 0.0002:
				break
			downstream += advance_along
		var bounded: float = clampf(cross_stream, view.bank_y_at(downstream, view.FAR_EDGE) + view.HULL_CLEARANCE,
			view.bank_y_at(downstream, view.NEAR_EDGE) - view.HULL_CLEARANCE)
		if not is_equal_approx(bounded, cross_stream):
			# Si roca y orilla cierran el paso, quedarse del lado de aproximación.
			var side := -1.0 if downstream <= rock.at.x else 1.0
			var center: Vector2 = view.river_point(rock.at.x, rock.at.y)
			for step in ceili(rock.radius + 45):
				cross_stream = bounded
				if rock.separation(center, position(view), heading).length() < 0.001:
					break
				downstream += side
				bounded = clampf(cross_stream, view.bank_y_at(downstream, view.FAR_EDGE) + view.HULL_CLEARANCE,
					view.bank_y_at(downstream, view.NEAR_EDGE) - view.HULL_CLEARANCE)
		var normal := correction.normalized()
		paddle_velocity -= normal * minf(0, paddle_velocity.dot(normal))
		slide -= normal * minf(0, slide.dot(normal))
		# Si dos caras no dejan pasar el casco, no empujar a través de la primera.
		for other in view.rocks:
			if other == rock or absf(other.at.x - downstream) > (other.radius + 45) * 1.6:
				continue
			if other.separation(view.river_point(other.at.x, other.at.y), position(view), heading).length() > 0.01:
				downstream = last_pose.x
				cross_stream = last_pose.y
				heading = last_pose.z
				break
