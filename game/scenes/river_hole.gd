@tool
extends RefCounted

# El hueco que se arma detrás de una roca tapada: el agua cae por detrás de ella y
# parte vuelve hacia la roca, con espuma. Vale igual sobre un escalón, donde la
# caída es la del escalón, que en agua pareja, donde el agua sube apenas sobre la
# roca, cae detrás y recupera su altura.
# Los chicos frenan; los grandes retienen, y se sale remando o por un costado.
const SWELL := 5.0 # Lo que cae el agua detrás de una roca que casi asoma.
const MUFFLE := 14.0 # Cuánta agua encima hace falta para que se note mucho menos.
const GRIP := 2.2 # Cuánto frena: arriba de 1, los más fuertes hacen volver el agua.
const SPILL := 0.16 # Cuánto escurre hacia los costados: por ahí suelta.
const RUN := 7.0 # Largo de la caída fuera de un escalón.
var rock
var riser # El escalón que tiene la roca, si tiene.
var fall: float
var run: float
var length: float # Hasta dónde llega, desde el pie de la caída.
var power: float # De 0 a 1: ancho de la roca por lo que cae el agua.


func _init(covered_rock, ledge = null) -> void:
	rock = covered_rock
	riser = ledge
	fall = riser.drop + riser.HUMP if riser else SWELL * exp(-rock.cover / MUFFLE)
	run = riser.run if riser else RUN
	length = 22.0 + rock.radius * 0.9
	power = clampf((rock.shoulders.y - rock.shoulders.x) / 80.0, 0.0, 1.0) * clampf(fall / 4.5, 0.0, 1.0)


# Dónde empieza a caer el agua. En un escalón sigue el contorno de la roca; con más
# agua encima las aristas no llegan arriba y queda una medialuna.
func lip(y: float) -> float:
	if riser:
		return riser.at + riser.shift(clampf(y / riser.half, -1.0, 1.0))
	var out := clampf((y - middle()) / (rock.shoulders.y - rock.shoulders.x) * 2.0, -1.4, 1.4)
	return rock.at.x + rock.radius * (0.65 - 0.4 * out * out)


func middle() -> float:
	return rock.at.y + (rock.shoulders.x + rock.shoulders.y) * 0.5


# 1 detrás de la roca; se apaga justo afuera de sus costados.
func width_at(y: float) -> float:
	return 1.0 - smoothstep(0.0, rock.radius * 0.35, rock.beside(y))


# Cuánto retiene el agua en un punto.
func hold(p: Vector2) -> float:
	if p.x < rock.at.x - rock.radius or p.x > rock.at.x + rock.radius + 80.0 + length:
		return 0.0
	var wide := width_at(p.y)
	if wide <= 0.0:
		return 0.0
	var from := lip(p.y)
	return power * wide * smoothstep(from, from + run, p.x) * (1.0 - smoothstep(from + run + length * 0.45, from + run + length, p.x))


# Cuánto lo sufre un casco: toda la fuerza del hueco desde donde el agua ya no lo deja
# seguir, que es donde se queda trabado, y no recién en el fondo.
func grab(p: Vector2) -> float:
	return power * minf(1.0, hold(p) * GRIP)


# La corriente frenada, que además escurre hacia el costado más cercano.
func bend(p: Vector2, flow: Vector2, onward: Vector2, speed: float) -> Vector2:
	var held := hold(p)
	if held <= 0.0:
		return flow
	return flow * (1.0 - GRIP * held) + Vector2(-onward.y, onward.x) * clampf((p.y - middle()) / 6.0, -1.0, 1.0) * speed * SPILL * held / maxf(power, 0.01)


# Fuera de un escalón: lomo sobre la roca, valle detrás y vuelta a la altura.
func swell(s: float, y: float) -> float:
	if riser:
		return 0.0
	var wide := width_at(y)
	if wide <= 0.0:
		return 0.0
	var from := lip(y)
	var up := fall * 0.4
	var down := fall - up
	if s <= from:
		return wide * up * smoothstep(rock.at.x - rock.radius * 1.8, rock.at.x, s)
	if s <= from + run:
		return wide * lerpf(up, -down, (s - from) / run)
	return -wide * down * (1.0 - smoothstep(from + run, from + run + length * 0.7, s))
