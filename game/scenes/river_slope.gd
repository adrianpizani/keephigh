@tool
extends RefCounted

# Desnivel de un río: escalones cortos que cruzan el cauce. Dice a qué altura está
# el agua en cada punto y dibuja la caída. No cambia la corriente.
const FROTH := 30.0 # Largo de la espuma al pie de un escalón alto.
const FACE := Color(0.50, 0.76, 0.75, 0.62)
const RIM := Color(0.86, 0.96, 0.93, 0.5)


# Un escalón. El mapa sólo dice dónde está, cuánto baja y cuánto se proyectan sus
# puntas sobre las costas; la forma sale de estas reglas:
# - Es una medialuna: el centro queda río arriba y los brazos bajan por las costas.
# - En una curva, el brazo largo va por la margen de afuera. En una recta, por
#   donde diga el mapa o por las dos.
# - Si un brazo pisa al escalón que sigue, los dos brazos se acortan.
# - Una roca al ras forma parte del borde: el agua le pasa por encima, con un lomo
#   leve, y cae detrás de ella.
# - Una roca que sobresale parte el borde: a sus costados la caída es más abrupta.
# - Entre dos rocas vecinas que sobresalen se arma una bajada: agua más oscura, sin
#   espuma, que cae más tendida y termina en punta. Junto a un hueco no hay.
# - El borde es quebrado, como roca.
class Riser extends RefCounted:
	const NODES := 13
	const TONGUE_GAP := Vector2(20.0, 120.0) # Entre rocas más juntas no pasa; más lejos, no se encauza.
	const HUMP := 1.4 # Cuánto levanta el agua una roca al ras.
	var at: float # Dónde empieza, en el medio del cauce.
	var drop: float
	var arms: float # Cuánto se proyectan las puntas río abajo.
	var lean: float # Qué brazo es más largo: -1, el izquierdo; 1, el derecho.
	var run: float # Largo de la caída donde es más abrupta.
	var froth: float # Largo de la espuma: los más bajos hacen menos.
	var half: float
	var jag := PackedFloat32Array() # Quiebres del borde, de margen a margen.
	var mouths := [] # Bajadas: centro y medio ancho.
	var flush := [] # Rocas al ras sobre el borde.
	var split := [] # Rocas que lo parten.

	# `bend`: cuánto dobla el cauce ahí, en radianes cada 100 unidades; positivo
	# hacia la derecha.
	func _init(data: Array, bend: float, half_width: float) -> void:
		at = data[0]
		drop = data[1]
		arms = data[2]
		lean = data[3] if absf(bend) < 0.03 else clampf(-bend * 5.0, -0.85, 0.85)
		half = half_width
		run = 5.5 + drop
		froth = FROTH * clampf(drop / 10.0, 0.45, 1.0)
		var rng := RandomNumberGenerator.new()
		rng.seed = int(at * 31.0) # Siempre el mismo escalón.
		var side := 1.0
		for i in NODES:
			jag.append(side * rng.randf_range(1.0, 9.0))
			if rng.randf() < 0.7:
				side = -side

	func arm(u: float) -> float:
		return arms * (1.0 + lean * signf(u)) * pow(absf(u), 2.3)

	# El borde sin rocas. `u` va de -1, margen izquierda, a 1, margen derecha.
	func edge(u: float) -> float:
		var place := (u + 1.0) * 0.5 * (NODES - 1)
		var i := mini(floori(place), NODES - 2)
		return arm(u) + lerpf(jag[i], jag[i + 1], place - i)

	func shift(u: float) -> float:
		var here := edge(u)
		for rock in flush:
			here = lerpf(here, maxf(here, rock.rear(u * half) + 2.0 - at), covered(rock, u))
		return here

	# 1 a lo ancho de la roca; se apaga justo afuera.
	func covered(rock, u: float) -> float:
		return 1.0 - smoothstep(0.0, rock.radius * 0.35, rock.beside(u * half))

	# La roca toma el borde si está encima de él. Devuelve si lo tocó.
	func take(rock) -> bool:
		if absf(at + edge(clampf(rock.at.y / half, -1.0, 1.0)) - rock.at.x) > rock.radius * 0.8:
			return false
		(flush if rock.flush else split).append(rock)
		rock.ledge = drop
		return true

	# Con todas las rocas en su lugar, busca los pasos entre una y la siguiente.
	func open_mouths() -> void:
		mouths.clear()
		var line := split + flush
		line.sort_custom(func(a, b): return a.at.y < b.at.y)
		for i in range(1, line.size()):
			var from: float = line[i - 1].at.y + line[i - 1].shoulders.y
			var to: float = line[i].at.y + line[i].shoulders.x
			if not line[i - 1].flush and not line[i].flush and to - from >= TONGUE_GAP.x and to - from <= TONGUE_GAP.y:
				mouths.append(Vector2(from + to, to - from) * 0.5 / half)

	# Cuánto se acentúa la caída junto a una roca que sobresale.
	func bite(u: float) -> float:
		var most := 0.0
		for rock in split:
			most = maxf(most, 1.0 - smoothstep(rock.radius * 0.3, rock.radius * 1.2, rock.beside(u * half)))
		return most * (1.0 - open_at(u))

	# El lomo: sube sobre la roca y se pierde en la caída.
	func hump(s: float, u: float) -> float:
		var most := 0.0
		for rock in flush:
			most = maxf(most, HUMP * covered(rock, u) * smoothstep(rock.at.x - rock.radius * 1.6, rock.at.x, s))
		return most

	# Cuánto se aplana la caída: 1 en el medio de una bajada.
	func open_at(u: float) -> float:
		var most := 0.0
		for mouth: Vector2 in mouths:
			most = maxf(most, 1.0 - pow(minf(absf(u - mouth.x) / mouth.y, 1.0), 1.7))
		return most

	# Hasta dónde llega la lengua de una bajada: más larga cuanto más ancho el paso.
	func tongue(u: float) -> float:
		var most := 0.0
		for mouth: Vector2 in mouths:
			if absf(u - mouth.x) < mouth.y:
				most = clampf(mouth.y * half * 1.8, 34.0, 76.0)
		return most

	# Medido río abajo, un brazo que corre a lo largo de la costa ocupa más.
	func stretch(u: float) -> float:
		var tilt := (arm(minf(u + 0.02, 1.0)) - arm(maxf(u - 0.02, -1.0))) / (0.04 * half)
		return minf(sqrt(1.0 + tilt * tilt), 2.6)

	func run_at(u: float) -> float:
		return maxf(face_run(u), tongue(u) * open_at(u))

	# Largo de la caída sin contar las bajadas: la cara que se dibuja.
	func face_run(u: float) -> float:
		return run * stretch(u) * lerpf(1.0, 0.7, bite(u))

	func fallen(s: float, u: float) -> float:
		var lift := hump(s, u)
		return (drop + lift) * clampf((s - at - shift(u)) / run_at(u), 0.0, 1.0) - lift

	# Los bordes de la caída y de la espuma: en el medio del cauce y en `u`.
	func marks(u: float) -> Array:
		var from := at + shift(u)
		var foot := from + run_at(u)
		var foam := froth * stretch(u) * lerpf(1.0, 1.7, bite(u))
		return [Vector2(at, from), Vector2(at + run, foot), Vector2(at + run + froth * 0.45, foot + foam * 0.45), Vector2(at + run + froth, foot + foam)]


var half_width: float # A qué distancia del medio están las puntas.
var length: float # Largo del tramo que se repite.
var risers := []
var drop := 0.0 # Lo que baja el tramo entero.
var trains := [] # Tandas de olas (`river_wave.gd`).
var holes := [] # Los huecos del río; acá importan los que mueven la altura solos.


# `turn` da el rumbo del cauce en cada sección.
func _init(reach: float, half: float, steps: Array, turn: Callable) -> void:
	length = reach
	half_width = half
	for data: Array in steps:
		var bend: float = turn.call(data[0] + 50.0) - turn.call(data[0] - 50.0)
		risers.append(Riser.new(data, bend, half))
		drop += risers[-1].drop
	for i in range(risers.size() - 2, -1, -1):
		while risers[i].arms > 0.0 and air(risers[i], risers[i + 1]) < 12.0:
			risers[i].arms = maxf(risers[i].arms - 2.0, 0.0)


# Cuánta agua plana queda, donde menos hay, entre la espuma de un escalón y el
# borde del siguiente.
func air(riser: Riser, next: Riser) -> float:
	var least := INF
	for i in 41:
		var u := i / 20.0 - 1.0
		least = minf(least, next.marks(u)[0].y - riser.marks(u)[3].y)
	return least


func side(across: float) -> float:
	return clampf(across / half_width, -1.0, 1.0)


# Siempre baja, también de una vuelta a la siguiente.
func level(s: float, across := 0.0) -> float:
	var lap := floorf(s / length)
	var x := s - lap * length
	var u := side(across)
	var fallen := lap * drop
	for riser: Riser in risers:
		fallen += riser.fallen(x, u)
	return swell(x, across) - fallen


# Lo que suben y bajan las olas y los huecos que están fuera de un escalón.
func swell(s: float, across: float) -> float:
	var total := 0.0
	for hole in holes:
		total += hole.swell(s, across)
	return total + wave(s, across)


func wave(s: float, across: float) -> float:
	var total := 0.0
	for train in trains:
		total += train.height(s, across)
	return total


# Cuánta espuma de ola rota hay en un punto.
func foam(s: float, across: float) -> float:
	var most := 0.0
	for train in trains:
		most = maxf(most, train.foam(s, across))
	return most


# Dónde tienen que caer las secciones de las mallas, en el medio del cauce.
func breaks() -> Array[float]:
	var found: Array[float] = []
	for riser: Riser in risers:
		for mark: Vector2 in riser.marks(0.0):
			found.append(mark.x)
	return found


# Tuerce una sección de la malla para que siga la forma de los escalones vecinos.
# Entre uno y otro pasa de a poco de una forma a la siguiente; lejos, no la toca.
func warp(s: float, across: float) -> float:
	const NEAR := 260.0
	var u := side(across)
	var last := Vector2(-INF, 0.0) # Dónde terminó el anterior y cuánto corría la sección.
	for riser: Riser in risers:
		if s > riser.at + riser.run + riser.froth + NEAR:
			continue
		if s < riser.at - NEAR:
			break
		var marks: Array = riser.marks(u)
		if s < riser.at:
			var gap := minf(NEAR, riser.at - last.x)
			return (s + (marks[0].y - marks[0].x) * clampf(1.0 - (riser.at - s) / gap, 0.0, 1.0)
				+ last.y * clampf(1.0 - (s - last.x) / gap, 0.0, 1.0))
		for k in 3:
			if s <= marks[k + 1].x:
				return lerpf(marks[k].y, marks[k + 1].y, inverse_lerp(marks[k].x, marks[k + 1].x, s))
		last = Vector2(marks[3].x, marks[3].y - marks[3].x)
	return s + last.y * clampf(1.0 - (s - last.x) / NEAR, 0.0, 1.0)


# Espuma al pie de cada escalón: nace en la caída y se deshace en el plano. En las
# bajadas el agua pasa lisa.
func froth(s: float, across: float) -> float:
	var most := 0.0
	var u := side(across)
	for riser: Riser in risers:
		if s < riser.at - 40.0 or s > riser.at + riser.arms * 2.0 + 120.0:
			continue
		var marks: Array = riser.marks(u)
		if s > marks[0].y and s < marks[3].y:
			most = maxf(most, smoothstep(lerpf(marks[0].y, marks[1].y, 0.6), marks[1].y, s)
				* (1.0 - smoothstep(lerpf(marks[1].y, marks[3].y, 0.3), marks[3].y, s)) * (1.0 - riser.open_at(u)))
	return most


# La cara de cada escalón: un solo tono plano, que se apaga en las bajadas, y un
# filo claro arriba. Los mínimos sólo llevan filo junto a una roca que los parte.
func build_faces(view) -> ArrayMesh:
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	const LANES := 110
	for riser: Riser in risers:
		var left: float = view.bank_y_at(riser.at, view.FAR_EDGE)
		var right: float = view.bank_y_at(riser.at, view.NEAR_EDGE)
		for rim: bool in [false, true]:
			for j in LANES:
				var corners := []
				var u := side(lerpf(left, right, (j + 0.5) / LANES))
				var accent: float = riser.bite(u)
				if rim and riser.drop <= 4.0 and accent < 0.1:
					continue
				for lane: int in [j, j + 1]:
					var across := lerpf(left, right, lane / float(LANES))
					var marks: Array = riser.marks(side(across))
					for s: float in [marks[0].y - 3.5, marks[0].y] if rim else [marks[0].y, marks[0].y + riser.face_run(side(across))]:
						corners.append(view.iso(view.river_point(s, across), 0.0))
				var tint := RIM if rim else FACE
				# En una bajada la cara se apaga de a poco, sin cortarse: ahí sigue `add_glide`.
				tint.a *= 1.0 - 0.72 * smoothstep(0.0, 0.85, riser.open_at(u))
				if rim and riser.drop <= 4.0:
					tint.a *= accent
				elif not rim:
					tint.a *= lerpf(1.0, 0.85 / FACE.a, accent)
				quad(points, colors, [corners[0], corners[1], corners[3], corners[2]], tint)
	for hole in holes:
		if not hole.riser:
			add_lip(view, hole, points, colors)
	return to_mesh(points, colors)


# La misma cara, sólo detrás de una roca tapada.
func add_lip(view, hole, points: PackedVector2Array, colors: PackedColorArray) -> void:
	const LANES := 20
	var rock = hole.rock
	var from: float = rock.at.y + rock.shoulders.x - rock.radius * 0.3
	var to: float = rock.at.y + rock.shoulders.y + rock.radius * 0.3
	for j in LANES:
		var corners := []
		for lane: int in [j, j + 1]:
			var y := lerpf(from, to, lane / float(LANES))
			var lip: float = hole.lip(y)
			for s: float in [lip, lip + hole.run]:
				corners.append(view.iso(view.river_point(s, y), 0.0))
		var tint := FACE
		tint.a *= hole.width_at(lerpf(from, to, (j + 0.5) / LANES)) * clampf(hole.fall / 3.5, 0.0, 1.0)
		quad(points, colors, [corners[0], corners[1], corners[3], corners[2]], tint)


static func quad(points: PackedVector2Array, colors: PackedColorArray, corners: Array, color: Color) -> void:
	for k: int in [0, 1, 2, 0, 2, 3]:
		points.append(corners[k])
		colors.append(color)


static func to_mesh(points: PackedVector2Array, colors: PackedColorArray) -> ArrayMesh:
	if points.is_empty():
		return null
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
