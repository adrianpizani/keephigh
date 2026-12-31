@tool
extends Node2D

# Espuma con volumen: el colchón que se levanta detrás de la caída de un hueco y la
# almohada contra la cara de una roca grande.
# Son capas apiladas de la misma malla, cada una un poco más arriba; el shader
# recorta en cada capa lo que llega a esa altura. Es sólo dibujo: lo que frena
# sale de `river_hole.gd`. La espuma rueda hacia la roca, como en un hueco real, más
# de lo que el agua empuja al kayak. Se dibuja dos veces: debajo del kayak y, sólo lo
# que pasa la altura de la cubierta, encima. Sin esta capa queda la espuma plana de siempre.
const SHADER := preload("res://scenes/river_foam.gdshader")
const LAYERS := 15
const TALL := 15.0 # Alto del colchón en el hueco más fuerte.
const GRID := 5.0
const ROLL := 42.0 # Con qué rapidez rueda hacia la roca en el hueco más fuerte.
const SPREAD := 14.0 # Y hacia los costados, por donde el agua escapa.
const FRAY := 11.0 # Hasta dónde se deshilacha el borde.
const DECK := 7.0 # Altura de la cubierta: la espuma que la pasa tapa el casco.
const PILLOW_TALL := 12.0 # Alto de la almohada contra la cara más ancha.
const PILLOW_ROLL := 10.0 # Con qué rapidez rebota de la cara.
const PILLOW_FRONT := 24.0 # Frente más angosto con espuma de volumen.
const PILLOW_LEAST := 0.35 # Y cuánto tiene que pegarle la corriente.
const PILLOW_ROOM := 30.0 # Lejos de la orilla: por ahí se rema.
const TAIL_WIDTH := 36.0 # Ancho de la roca más chica que deja espuma en su eddyline.
const TAIL_TALL := 5.8
const TAIL_REACH := 0.5 # Hasta qué parte de la estela llega.
const TO_LIGHT := Vector2(-4.0, -4.0) # Hacia arriba de la pantalla, sobre el suelo.
var mesh: ArrayMesh
var pieces := [] # La malla, en pedazos (`river_pieces.gd`).
var surface
var only_front := false
# Qué parte de las capas se dibuja. Con 0.66 queda la espuma de calidad baja: casi igual y
# hasta 0,9 ms más barata por cuadro (`docs/07-roadmap.md`). Va antes de armar la malla.
var thrift := 1.0


func _init(from, noise: Texture2D, top_speed: float) -> void:
	surface = from
	var paint := ShaderMaterial.new()
	paint.shader = SHADER
	paint.set_shader_parameter("noise", noise)
	paint.set_shader_parameter("top_speed", top_speed)
	material = paint


# La copia que va por encima del kayak.
func cover_boat() -> void:
	material.set_shader_parameter("deck", DECK)


func refresh(view, field, ratio: float) -> void:
	mesh = build(view, field, ratio)
	pieces = surface.Pieces.cut(mesh)
	queue_redraw()


func build(view, field, ratio: float) -> ArrayMesh:
	var points := PackedVector2Array()
	var ground := PackedVector2Array()
	var colors := PackedColorArray()
	var shape := PackedFloat32Array() # Alto del colchón ahí, altura de la capa y cuánto cambia el alto hacia la luz y cuánto choca la caída.
	var indices := PackedInt32Array()
	for hole in field.holes:
		add_cushion(view, field, hole, ratio, points, ground, colors, shape, indices)
	for rock in field.rocks:
		if rock.pillow > 0.0:
			add_pillow(view, field, rock, ratio, points, ground, colors, shape, indices)
		if rock.blunt < 0.6 and rock.shoulders.y - rock.shoulders.x > TAIL_WIDTH:
			for side: float in [-1.0, 1.0]:
				add_tail(view, field, rock, side, ratio, points, ground, colors, shape, indices)
	return to_mesh(points, ground, colors, shape, indices)


# La parte de cada almohada que va contra una cara que mira a la cámara: se pinta sobre la
# roca y debajo del kayak (`river_view.gd`).
func build_aprons(view, field, ratio: float) -> void:
	only_front = true
	for rock in field.rocks:
		rock.apron = null
		if rock.pillow > 0.0:
			var points := PackedVector2Array()
			var ground := PackedVector2Array()
			var colors := PackedColorArray()
			var shape := PackedFloat32Array()
			var indices := PackedInt32Array()
			add_pillow(view, field, rock, ratio, points, ground, colors, shape, indices)
			rock.apron = to_mesh(points, ground, colors, shape, indices)
	only_front = false


func to_mesh(points: PackedVector2Array, ground: PackedVector2Array, colors: PackedColorArray, shape: PackedFloat32Array, indices: PackedInt32Array) -> ArrayMesh:
	if indices.is_empty():
		return null
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = ground
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_CUSTOM0] = shape
	arrays[Mesh.ARRAY_INDEX] = indices
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return made


func add_cushion(view, field, hole, ratio: float, points: PackedVector2Array, ground: PackedVector2Array,
		colors: PackedColorArray, shape: PackedFloat32Array, indices: PackedInt32Array) -> void:
	var rock = hole.rock
	var left: float = rock.at.y + rock.shoulders.x - rock.radius * 0.3
	var right: float = rock.at.y + rock.shoulders.y + rock.radius * 0.3
	# La malla sobra alrededor: ahí el borde se deshace en espuma suelta.
	var rows := ceili((right - left + FRAY * 2.0) / GRID) + 1
	var steps := ceili((hole.length * 1.15 + FRAY) / GRID) + 2
	var tall: float = TALL * hole.power
	var spots := []
	for j in rows:
		var y := lerpf(left - FRAY, right + FRAY, j / float(rows - 1))
		var side := sin(PI * clampf((y - left) / (right - left), 0.0, 1.0))
		var outside := maxf(maxf(left - y, y - right), 0.0) / FRAY
		var from: float = hole.lip(y) + hole.run * 0.1
		var reach: float = hole.length * lerpf(0.5, 1.0, side)
		var away := clampf((y - hole.middle()) / (right - left) * 2.0, -1.0, 1.0)
		for i in steps:
			var along := lerpf(-FRAY, reach * 1.15, i / float(steps - 1))
			var t := along / reach
			var p := Vector2(from + along, y)
			var onward := Vector2.from_angle(view.bend_angle(p.x))
			var back: Vector2 = (-onward * ROLL + onward.orthogonal() * -away * SPREAD) * hole.power
			var flow: Vector2 = back.lerp(field.velocity(view, p.x, p.y) / ratio, smoothstep(0.35, 1.0, t)) / view.surface_layer.TOP_SPEED
			var world: Vector2 = view.river_point(p.x, p.y)
			# Sube de golpe contra la caída y baja de a poco río abajo. Más alto en el
			# medio, donde más cae; bajo en los costados.
			var body := sqrt(side) * lerpf(0.12, 1.0, side * side) * smoothstep(-0.03, 0.2, t) * (1.0 - smoothstep(0.35, 1.0, t))
			var rim := maxf(outside, maxf(-along / FRAY, (t - 0.95) / 0.2))
			spots.append([view.iso(world, 0), world, view.surface_layer.pack(flow), tall * body,
				side * (1.0 - smoothstep(0.1, 0.5, t)), clampf(rim, 0.0, 1.0), 0.0])
	stack(spots, rows, steps, LAYERS, tall * 1.3, points, ground, colors, shape, indices)


# Qué rocas llevan almohada con volumen: las de cara ancha, con la corriente de frente y
# al alcance del kayak. En las chicas y en las de orilla alcanza con la espuma plana.
func choose_pillows(view, field) -> void:
	for rock in field.rocks:
		rock.pillow = 0.0
		if rock.front < PILLOW_FRONT or rock.blunt < 0.5:
			continue
		var most := 0.0
		for spot: Array in rim(view, field, rock):
			var p: Vector2 = spot[0]
			var room := minf(p.y - view.bank_y_at(p.x, view.FAR_EDGE), view.bank_y_at(p.x, view.NEAR_EDGE) - p.y)
			if room > PILLOW_ROOM:
				most = maxf(most, spot[2])
		if most > PILLOW_LEAST:
			rock.pillow = most


# El contorno de la roca, de a pasos: un punto junto a la cara, hacia dónde mira y cuánta
# almohada hay ahí.
func rim(view, field, rock) -> Array:
	var found := []
	var count: int = rock.outline.size()
	for i in count:
		var a: Vector2 = rock.outline[i]
		var b: Vector2 = rock.outline[(i + 1) % count]
		var normal: Vector2 = rock.face_normal(i)
		var before: Vector2 = (normal + rock.face_normal((i + count - 1) % count)).normalized()
		var after: Vector2 = (normal + rock.face_normal((i + 1) % count)).normalized()
		var steps := maxi(1, ceili(a.distance_to(b) / GRID))
		for k in steps:
			var t := k / float(steps)
			var out := (before.lerp(normal, t * 2.0) if t < 0.5 else normal.lerp(after, t * 2.0 - 1.0)).normalized().rotated(rock.turn)
			var edge := a.lerp(b, t).rotated(rock.turn)
			var p: Vector2 = view.river_beside(rock.at, edge + out * 4.0)
			field.velocity(view, p.x, p.y)
			var room := minf(p.y - view.bank_y_at(p.x, view.FAR_EDGE), view.bank_y_at(p.x, view.NEAR_EDGE) - p.y)
			found.append([p, out, field.struck.x * smoothstep(0.5, 0.8, -rock.face_normal(i).x) * smoothstep(0.0, 15.0, room), edge])
	return found


# La almohada: el agua que choca se amontona contra la cara y se va por los costados.
func add_pillow(view, field, rock, ratio: float, points: PackedVector2Array, ground: PackedVector2Array,
		colors: PackedColorArray, shape: PackedFloat32Array, indices: PackedInt32Array) -> void:
	var edge := rim(view, field, rock)
	var count := edge.size()
	var much := PackedFloat32Array()
	for i in count: # Sin saltos de una cara a la siguiente.
		var total := 0.0
		for k in range(-2, 3):
			total += edge[posmod(i + k, count)][2] / 5.0
		much.append(total)
	var from := 0 # Donde no hay almohada: ahí se abre el contorno.
	for i in count:
		if much[i] < much[from]:
			from = i
	var tall := PILLOW_TALL * clampf(rock.front / 70.0, 0.65, 1.0)
	var width := clampf(9.0 + rock.front * 0.17, 13.0, 24.0)
	var rings := ceili((width + FRAY + 4.0) / GRID) + 1
	var run := []
	for i in count + 1:
		var here := posmod(from + i, count)
		var near := maxf(much[here], maxf(much[posmod(here + 1, count)], much[posmod(here - 1, count)]))
		if near > 0.04 and i < count:
			run.append(here)
			continue
		if run.size() > 2:
			var spots := []
			for column in run.size():
				var spot: Array = edge[run[column]]
				var strong: float = much[run[column]]
				for ring in rings:
					var away := lerpf(-4.0, width + FRAY, ring / float(rings - 1))
					var p: Vector2 = view.river_beside(rock.at, spot[3] + spot[1] * away)
					var t := maxf(away, 0.0) / (width * lerpf(0.55, 1.0, strong))
					var flow: Vector2 = field.velocity(view, p.x, p.y) / ratio * 0.6 + spot[1] * PILLOW_ROLL * strong * (1.0 - smoothstep(0.3, 1.0, t))
					var world: Vector2 = view.river_point(p.x, p.y)
					var rim_at := maxf((t - 0.8) / 0.5, 1.0 - strong / 0.15)
					spots.append([view.iso(world, 0), world, view.surface_layer.pack(flow / view.surface_layer.TOP_SPEED),
						tall * smoothstep(0.02, 0.75, strong) * (1.0 - smoothstep(0.1, 1.0, t)), strong * (1.0 - smoothstep(0.1, 0.6, t)), clampf(rim_at, 0.0, 1.0),
						1.0 if spot[1].rotated(view.bend_angle(rock.at.x) - rock.turn).dot(Vector2.ONE) > 0.0 else 0.0])
			stack(spots, run.size(), rings, ceili(tall), tall * 1.3, points, ground, colors, shape, indices, true)
		run = []


# Una roca de punta o en diagonal no junta espuma adelante: la deja roca abajo, donde el
# agua que resbaló por su cara se encuentra con la del remanso. Va sobre la eddyline, más
# del lado por donde sale el agua.
func add_tail(view, field, rock, side: float, ratio: float, points: PackedVector2Array, ground: PackedVector2Array,
		colors: PackedColorArray, shape: PackedFloat32Array, indices: PackedInt32Array) -> void:
	var from: Vector2 = rock.wake_point(0.08, side)
	var room := minf(from.y - view.bank_y_at(from.x, view.FAR_EDGE), view.bank_y_at(from.x, view.NEAR_EDGE) - from.y)
	if room < PILLOW_ROOM:
		return
	# De qué lado termina la cara larga: la esquina que queda más abajo.
	var corner := Vector2.ZERO
	for p: Vector2 in rock.outline:
		corner.x = p.x if is_equal_approx(p.y, rock.shoulders.x) else corner.x
		corner.y = p.x if is_equal_approx(p.y, rock.shoulders.y) else corner.y
	var later: float = side * (corner.y - corner.x) / rock.radius
	var out: Vector2 = from + Vector2(0.0, side * 14.0)
	field.velocity(view, out.x, out.y)
	var strong: float = (1.0 - rock.blunt) * lerpf(0.55, 1.0, smoothstep(-0.3, 0.3, later)) * smoothstep(0.35, 0.8, field.rush)
	if strong < 0.2:
		return
	var tall := TAIL_TALL * clampf(rock.radius / 40.0, 0.7, 1.2)
	var wide := clampf(rock.radius * 0.28, 8.0, 13.0)
	# Nace en la esquina, no antes.
	var born := maxf(0.0, rock.progress(rock.at.x + (corner.x if side < 0.0 else corner.y)) - 0.02)
	var reach := TAIL_REACH * (1.0 - born)
	var long: float = rock.wake_length() * reach
	var columns := ceili(long / GRID) + 1
	var lanes := ceili((wide + FRAY) * 2.0 / GRID) + 1
	var spots := []
	for i in columns:
		var t := i / float(columns - 1)
		var middle: Vector2 = rock.wake_point(born + t * reach, side)
		var next: Vector2 = rock.wake_point(born + t * reach + 0.02, side)
		# Angosta al salir, se abre y después se deshace de a pedazos.
		var here := wide * lerpf(0.45, 1.0, smoothstep(0.0, 0.35, t)) * lerpf(1.0, 0.55, smoothstep(0.4, 1.0, t))
		for j in lanes:
			var off := lerpf(-wide - FRAY, wide + FRAY, j / float(lanes - 1))
			var p := Vector2(middle.x, middle.y + off)
			var world: Vector2 = view.river_point(p.x, p.y)
			var away := absf(off) / here
			var body := strong * smoothstep(0.0, 0.12, t) * pow(1.0 - t, 1.4) * (1.0 - smoothstep(0.1, 1.0, away))
			for other in field.rocks_near(p.x): # Junto a otra roca, el agua es de ella.
				if other != rock:
					body *= smoothstep(0.0, 14.0, other.contact(world - view.river_point(other.at.x, other.at.y))[0])
			var along: Vector2 = (view.river_point(next.x, next.y) - view.river_point(middle.x, middle.y)).normalized()
			var flow: Vector2 = (along * 45.0).lerp(field.velocity(view, p.x, p.y) / ratio, 0.4)
			spots.append([view.iso(world, 0), world, view.surface_layer.pack(flow / view.surface_layer.TOP_SPEED), tall * body,
				0.0, clampf(maxf((away - 0.5) / 0.7, 0.7 * t * t), 0.0, 1.0), 0.0])
	stack(spots, columns, lanes, ceili(tall), tall * 1.3, points, ground, colors, shape, indices, true)


# Apila la malla en capas. Cada punto trae lugar en pantalla y en el suelo, corriente,
# alto de la espuma, cuánto choca, si es el borde y si va delante
# de su roca, con la cara hacia la cámara. `soft`: se renueva más despacio que la de un hueco.
func stack(spots: Array, rows: int, steps: int, layers: int, top: float, points: PackedVector2Array, ground: PackedVector2Array,
		colors: PackedColorArray, shape: PackedFloat32Array, indices: PackedInt32Array, soft := false) -> void:
	# Cuánto más alto es el colchón un paso hacia la luz: con eso se sombrea el frente.
	for j in rows:
		for i in steps:
			var a: Array = spots[j * steps + maxi(i - 1, 0)]
			var b: Array = spots[j * steps + mini(i + 1, steps - 1)]
			var c: Array = spots[maxi(j - 1, 0) * steps + i]
			var d: Array = spots[mini(j + 1, rows - 1) * steps + i]
			var along: Vector2 = b[1] - a[1]
			var across: Vector2 = d[1] - c[1]
			var step := Transform2D(along, across, Vector2.ZERO).affine_inverse() * TO_LIGHT if absf(along.cross(across)) > 1.0 else Vector2.ZERO
			spots[j * steps + i].append((b[3] - a[3]) * step.x + (d[3] - c[3]) * step.y)
	layers = maxi(2, roundi(layers * thrift))
	for layer in layers:
		var height := top * layer / layers
		var first := points.size()
		for spot: Array in spots:
			points.append(spot[0] - Vector2(0.0, height))
			ground.append(spot[1])
			colors.append(Color(spot[2].x, spot[2].y, spot[5], 0.75 if soft else 1.0))
			shape.append_array(PackedFloat32Array([spot[3], height, spot[7], spot[4]]))
		for j in range(1, rows):
			for i in range(1, steps):
				var here := j * steps + i
				var most := 0.0
				for corner: int in [here - steps - 1, here - steps, here, here - 1]:
					most = maxf(most, spots[corner][3])
				if only_front and spots[here][6] + spots[here - steps][6] < 1.0:
					continue
				# Hasta acá no llega ni el bulto más alto: no se dibuja.
				if height > most * 1.35 + 2.5 * sqrt(most) + 7.0:
					continue
				var k := first + here
				indices.append_array(PackedInt32Array([k - steps - 1, k - steps, k, k - steps - 1, k, k - 1]))


func _draw() -> void:
	surface.draw_reaches(self, pieces)
