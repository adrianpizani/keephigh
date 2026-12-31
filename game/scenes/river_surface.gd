@tool
extends Node2D

# Lo que queda debajo de todo: el fondo y, encima, la piel del agua en
# movimiento. Sólo consulta el campo; no cambia por dónde va nada.
const SHADER := preload("res://scenes/river_surface.gdshader")
const STEP := 14.0 # Distancia entre secciones de la malla.
const ROWS := 25
const TOP_SPEED := 165.0
const SIGHT := 1600.0
const Sunken := preload("res://scenes/river_rock_sunken.gd")
const Pieces := preload("res://scenes/river_pieces.gd")
const MARGIN := 100.0 # Lo que el agua viva se sale de su malla.
const SLACK := 120.0 # Cuánto se corre la cámara antes de volver a elegir qué se dibuja.
# Las mallas van en pedazos (`river_pieces.gd`).
var bed := []
var bases := [] # Lo hundido de las rocas, sobre el fondo y bajo el agua.
var skin := []
const Shoal := preload("res://scenes/river_shoal.gd")
var shoal := [] # El fondo de la franja somera.
var pebbles := [] # Y sus piedras.
var shoals := Node2D.new()
const Wave := preload("res://scenes/river_wave.gd")
var swells := [] # El cuerpo de las olas.
var waves := Node2D.new()
var breakers := [] # La espuma de las olas que rompen.
var surf := Node2D.new()
var leaps := [] # Las gotas que saltan.
var drops := Node2D.new()
var surf_over := Node2D.new() # La misma, por encima del kayak.
const Slide := preload("res://scenes/river_slide.gd")
var slick := [] # El agua lisa que se monta sobre las rocas, del lado que ellas tapan.
var slides := Node2D.new()
var stones := Node2D.new()
var layer := Node2D.new()
const Foam := preload("res://scenes/river_foam.gd")
var cushions: Foam
var spray: Foam # La misma espuma, por encima del kayak: la agrega `river_view.gd`.
var breakers_over := [] # De la espuma de las olas, lo que puede tapar al kayak.
var near_reaches := [0] # Repeticiones del tramo que alcanza a ver la cámara.
var sight := Rect2() # Y qué parte de la pantalla del río: lo de afuera no se dibuja.


func _init() -> void:
	show_behind_parent = true
	var paint := ShaderMaterial.new()
	paint.shader = SHADER
	paint.set_shader_parameter("top_speed", TOP_SPEED)
	paint.set_shader_parameter("noise", make_noise())
	shoals.material = ShaderMaterial.new()
	shoals.material.shader = preload("res://scenes/river_shoal.gdshader")
	shoals.draw.connect(func(): draw_reaches(shoals, shoal))
	add_child(shoals)
	stones.draw.connect(draw_stones)
	add_child(stones)
	waves.material = ShaderMaterial.new()
	waves.material.shader = preload("res://scenes/river_wave.gdshader")
	waves.material.set_shader_parameter("noise", paint.get_shader_parameter("noise"))
	waves.material.set_shader_parameter("top_speed", TOP_SPEED)
	waves.draw.connect(func(): draw_reaches(waves, swells))
	add_child(waves)
	layer.material = paint
	layer.draw.connect(draw_skin)
	add_child(layer)
	for foam: Node2D in [surf, surf_over]:
		foam.material = ShaderMaterial.new()
		foam.material.shader = preload("res://scenes/river_wave_foam.gdshader")
		foam.material.set_shader_parameter("noise", paint.get_shader_parameter("noise"))
		foam.material.set_shader_parameter("top_speed", TOP_SPEED)
	surf.draw.connect(func(): draw_reaches(surf, breakers))
	surf_over.draw.connect(func(): draw_reaches(surf_over, breakers_over))
	add_child(surf)
	surf_over.material.set_shader_parameter("deck", Foam.DECK)
	cushions = Foam.new(self, paint.get_shader_parameter("noise"), TOP_SPEED)
	add_child(cushions)
	slides.material = ShaderMaterial.new()
	slides.material.shader = preload("res://scenes/river_slide.gdshader")
	slides.material.set_shader_parameter("noise", paint.get_shader_parameter("noise"))
	slides.draw.connect(func(): draw_reaches(slides, slick))
	add_child(slides)
	spray = Foam.new(self, paint.get_shader_parameter("noise"), TOP_SPEED)
	spray.cover_boat()
	spray.add_child(surf_over)
	drops.material = ShaderMaterial.new()
	drops.material.shader = preload("res://scenes/river_wave_drops.gdshader")
	drops.material.set_shader_parameter("noise", paint.get_shader_parameter("noise"))
	drops.draw.connect(func(): draw_reaches(drops, leaps))
	spray.add_child(drops)


static func make_noise() -> ImageTexture:
	var source := FastNoiseLite.new()
	source.seed = 1907
	source.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	source.frequency = 0.028
	source.fractal_type = FastNoiseLite.FRACTAL_NONE
	var image := source.get_seamless_image(Wave.NOISE_SIZE, Wave.NOISE_SIZE)
	image.convert(Image.FORMAT_L8)
	Wave.noise = image.get_data()
	return ImageTexture.create_from_image(image)


# El caudal multiplica todo el campo por igual: se guarda a ×1 y se acelera el
# reloj, sin rehacer la malla.
func advance(view, delta: float) -> void:
	var paint: ShaderMaterial = layer.material
	var last: float = paint.get_shader_parameter("flow_time") if paint.get_shader_parameter("flow_time") != null else 0.0
	last += delta * discharge(view)
	paint.set_shader_parameter("flow_time", last)
	cushions.material.set_shader_parameter("flow_time", last)
	for part: Node2D in [waves, surf, surf_over, drops, slides]:
		part.material.set_shader_parameter("flow_time", last)
	# Sólo hace falta con el kayak entre las olas.
	surf_over.visible = view.slope.trains.any(func(train): return view.who().downstream > train.start - 60.0 and view.who().downstream < train.finish + 60.0)
	surf_over.material.set_shader_parameter("boat", view.iso(view.boat_position(), 0))
	for train in view.slope.trains:
		train.now = last
	spray.material.set_shader_parameter("flow_time", last)
	spray.material.set_shader_parameter("boat", view.iso(view.boat_position(), 0))


# Qué parte del río se dibuja. Va después de mover la cámara: al saltar de lugar, o donde
# el río vuelve a empezar, un cuadro con lo anterior saldría sin agua.
func look(view) -> void:
	var focus: float = view.who().downstream
	var near := [0]
	if focus < SIGHT:
		near.append(-1)
	if focus > view.reach_length - SIGHT:
		near.append(1)
	var size: Vector2 = view.get_viewport_rect().size / view.camera.zoom
	var screen := Rect2(view.camera.position - size * 0.5, size).grow(MARGIN)
	if near != near_reaches or not sight.encloses(screen):
		near_reaches = near
		sight = screen.grow(SLACK)
		queue_redraw()
		shoals.queue_redraw()
		stones.queue_redraw()
		waves.queue_redraw()
		surf.queue_redraw()
		surf_over.queue_redraw()
		drops.queue_redraw()
		slides.queue_redraw()
		layer.queue_redraw()
		cushions.queue_redraw()
		spray.queue_redraw()


func discharge(view) -> float:
	return view.Field.DISCHARGE[view.discharge_index]


func refresh(view) -> void:
	var made: Array = Wave.build(view, view.water, view.slope.trains, discharge(view), func(flow): return pack(flow / TOP_SPEED))
	swells = Pieces.cut(made[0])
	breakers = Pieces.cut(made[1])
	breakers_over = Pieces.cut(made[1], func(arrays, k): return arrays[Mesh.ARRAY_COLOR][k].a * Wave.THICK * Wave.PILE < Foam.DECK)
	leaps = Pieces.cut(made[2])
	waves.queue_redraw()
	for foam in [surf, surf_over, drops]:
		foam.queue_redraw()
	cushions.choose_pillows(view, view.water)
	Slide.choose(view, view.water)
	slick = Pieces.cut(Slide.build(view, view.water))
	slides.queue_redraw()
	skin = Pieces.cut(build_skin(view, view.water))
	layer.queue_redraw()
	cushions.refresh(view, view.water, discharge(view))
	cushions.build_aprons(view, view.water, discharge(view))
	# Por encima del kayak, sólo las capas que pasan la cubierta.
	spray.pieces = Pieces.cut(cushions.mesh, func(arrays, k): return arrays[Mesh.ARRAY_CUSTOM0][k * 4 + 1] < Foam.DECK)
	spray.queue_redraw()


func place_bases(view) -> void:
	bases = Pieces.cut(Sunken.new().build(view, view.shore_stones + view.rocks + view.flush_rocks)) if view.water_clarity > 0.0 else []
	stones.queue_redraw()
	shoals.material.set_shader_parameter("clarity", view.water_clarity)
	if not shoal:
		shoal = Pieces.cut(Shoal.build_sand(view))
		pebbles = Pieces.cut(Shoal.build_stones(view))
	shoals.queue_redraw()


# La velocidad guardada en un color. El color tiene 256 pasos y corta lo que sobra:
# medio paso más y queda en el más cercano.
static func pack(flow: Vector2) -> Vector2:
	return flow.limit_length(1.0) * 0.5 + Vector2.ONE * (0.5 + 0.5 / 255.0)


func build_skin(view, field) -> ArrayMesh:
	var points := PackedVector2Array()
	var ground := PackedVector2Array()
	var colors := PackedColorArray()
	var lines := PackedFloat32Array()
	var foam := PackedFloat32Array() # Almohada, slide, fuerza de la corriente y si es la franja de una roca.
	var indices := PackedInt32Array()
	var sections := []
	var count := ceili(view.reach_length / STEP)
	for i in count + 1:
		sections.append(view.reach_length * i / count)
	sections.append_array(view.slope.breaks())
	sections.sort()
	var ratio := discharge(view)
	for i in sections.size():
		var s: float = sections[i]
		var at := minf(s, view.reach_length - 0.01)
		var left: float = view.bank_y_at(at, view.FAR_EDGE)
		var right: float = view.bank_y_at(at, view.NEAR_EDGE)
		for row in ROWS:
			var y := lerpf(left, right, row / float(ROWS - 1))
			# La malla sigue la forma de cada escalón.
			s = view.slope.warp(sections[i], y)
			at = minf(s, view.reach_length - 0.01)
			var froth: float = view.slope.froth(s, y)
			var p: Vector2 = view.river_point(s, y)
			var flow: Vector2 = field.velocity(view, at, y)
			var pillow: float = field.struck.x
			var sliding: float = field.struck.y
			for rock in field.rocks_near(at):
				if rock.slick > 0.0 and absf(at - rock.at.x) < rock.radius + rock.strike_reach():
					pillow = 0.0 # El slide no rompe: no hay espuma adelante.
					sliding *= 0.3
				if rock.pillow > 0.0 and absf(at - rock.at.x) < rock.radius + rock.strike_reach():
					pillow = field.struck.x * 0.35 # La almohada la dibuja la espuma con volumen.
			foam.append_array(PackedFloat32Array([maxf(pillow, froth), sliding, field.rush, 0.0]))
			flow = pack(flow / ratio / TOP_SPEED)
			points.append(view.iso(p, 0))
			ground.append(p)
			var calm := 1.0 # Sobre una ola el dibujo del agua lo pone ella.
			for train in view.slope.trains:
				calm = minf(calm, 1.0 - smoothstep(0.02, 0.16, train.strength(s, y)))
			colors.append(Color(flow.x, flow.y, minf(y - left, right - y) / 160.0 * calm))
			var line := eddyline(view, field, Vector2(at, y))
			lines.append_array(PackedFloat32Array([line.x, line.y, line.z, line.w]))
			if i > 0 and row > 0:
				var k := points.size() - 1
				indices.append_array(PackedInt32Array([k - ROWS - 1, k - ROWS, k, k - ROWS - 1, k, k - 1]))
	for rock in field.rocks:
		add_collar(view, field, rock, ratio, points, ground, colors, lines, foam, indices)
	for riser in view.slope.risers:
		for mouth: Vector2 in riser.mouths:
			var middle: float = mouth.x * riser.half
			var reach: float = riser.tongue(mouth.x)
			add_glide(view, field, middle, mouth.y * riser.half, reach * 0.3, reach * 2.0,
				func(y): return riser.at + riser.shift(clampf(y / riser.half, -1.0, 1.0)), 1.0, ratio, points, ground, colors, lines, foam, indices)
	for hole in field.holes:
		if not hole.riser: # El agua también llega lisa a la caída, sobre la roca.
			var half: float = (hole.rock.shoulders.y - hole.rock.shoulders.x) * 0.5
			add_glide(view, field, hole.middle(), half, half, hole.run, hole.lip, 0.8, ratio, points, ground, colors, lines, foam, indices)
		add_boil(view, field, hole, ratio, points, ground, colors, lines, foam, indices)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = ground
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_CUSTOM0] = lines
	arrays[Mesh.ARRAY_CUSTOM1] = foam
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {},
		(Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		| (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT))
	return mesh


# Agua lisa que se acelera: apenas más oscura. No tiene borde propio; se pierde de a
# poco hacia lo que tenga a cada lado, se afina río abajo y el shader la mueve.
func add_glide(view, field, middle: float, half: float, before: float, after: float, lip: Callable, strength: float,
		ratio: float, points: PackedVector2Array, ground: PackedVector2Array, colors: PackedColorArray,
		lines: PackedFloat32Array, foam: PackedFloat32Array, indices: PackedInt32Array) -> void:
	const LANES := 17
	var steps := ceili((before + after) / 5.0) + 1
	for j in LANES:
		var out := j / float(LANES - 1) * 2.0 - 1.0
		var y := middle + out * half * 1.25
		var from: float = lip.call(y)
		for i in steps:
			var along := lerpf(-before, after, i / float(steps - 1))
			var p := Vector2(from + along, y)
			var narrow := lerpf(1.0, 0.45, clampf(along / after, 0.0, 1.0))
			var body := maxf(0.0, 1.0 - pow(absf(out) / narrow, 2.0))
			var fade := smoothstep(-before, 0.0, along) * (1.0 - smoothstep(after * 0.15, after, along))
			var flow: Vector2 = field.velocity(view, p.x, p.y) / ratio / TOP_SPEED
			flow = pack(flow)
			var world: Vector2 = view.river_point(p.x, p.y)
			points.append(view.iso(world, 0))
			ground.append(world)
			colors.append(Color(flow.x, flow.y, 0.5))
			lines.append_array(PackedFloat32Array([1000.0, 0.0, 0.0, 0.0]))
			foam.append_array(PackedFloat32Array([strength * body * fade, 0.0, field.rush, 2.0]))
			if i > 0 and j > 0:
				var k := points.size() - 1
				indices.append_array(PackedInt32Array([k - steps - 1, k - steps, k, k - steps - 1, k, k - 1]))


# La espuma de un hueco, en una malla fina propia: nace de golpe al pie de la caída,
# siguiendo la roca, y se deshace río abajo. Más fuerte el hueco, más blanca y larga.
func add_boil(view, field, hole, ratio: float, points: PackedVector2Array, ground: PackedVector2Array,
		colors: PackedColorArray, lines: PackedFloat32Array, foam: PackedFloat32Array, indices: PackedInt32Array) -> void:
	var rock = hole.rock
	var left: float = rock.at.y + rock.shoulders.x - rock.radius * 0.35
	var right: float = rock.at.y + rock.shoulders.y + rock.radius * 0.35
	var rows := ceili((right - left) / 5.0) + 1
	# Un colchón tapa el arranque: la espuma plana sigue más allá y lo deshace. El
	# final no tiene un borde fijo: el shader lo corta en lenguas que cambian.
	const TAIL := 3.0
	var steps := ceili(hole.length * TAIL / 5.0) + 2
	for j in rows:
		var y := lerpf(left, right, j / float(rows - 1))
		var wide: float = hole.width_at(y)
		var from: float = hole.lip(y) + hole.run * 0.6
		# En los costados se deshace antes: queda una lengua, no un rectángulo.
		var reach: float = hole.length * lerpf(0.3 * TAIL, TAIL, sin(PI * j / float(rows - 1)))
		for i in steps:
			var t := i / float(steps - 1)
			var p := Vector2(from + reach * t, y)
			var flow: Vector2 = field.velocity(view, p.x, p.y) / ratio / TOP_SPEED
			flow = pack(flow)
			var world: Vector2 = view.river_point(p.x, p.y)
			points.append(view.iso(world, 0))
			ground.append(world)
			colors.append(Color(flow.x, flow.y, 0.5))
			lines.append_array(PackedFloat32Array([1000.0, 0.0, 0.0, 0.0]))
			var white: float = lerpf(0.4, 1.3, hole.power) * wide * minf(1.0, i) * (1.0 - smoothstep(0.35, 1.0, t))
			foam.append_array(PackedFloat32Array([white, smoothstep(0.15, 0.6, t), field.rush, 1.0]))
			if i > 0 and j > 0:
				var k := points.size() - 1
				indices.append_array(PackedInt32Array([k - steps - 1, k - steps, k, k - steps - 1, k, k - 1]))


# Franja fina de espuma pegada a las caras que reciben la corriente. La malla del
# río es demasiado gruesa para las piedras chicas: lo que pasa junto a ellas caía
# entre dos puntos. Es sólo dibujo; el empuje sale de `rock.strike`.
func add_collar(view, field, rock, ratio: float, points: PackedVector2Array, ground: PackedVector2Array,
		colors: PackedColorArray, lines: PackedFloat32Array, foam: PackedFloat32Array, indices: PackedInt32Array) -> void:
	var width := clampf(9.0 + rock.radius * 0.25, 11.0, 20.0)
	var size := lerpf(0.8, 1.25, smoothstep(8.0, 60.0, rock.breadth)) * lerpf(0.4, 1.0, rock.blunt)
	var count: int = rock.outline.size()
	var first := points.size()
	var columns := 0
	for i in count:
		var a: Vector2 = rock.outline[i]
		var b: Vector2 = rock.outline[(i + 1) % count]
		var normal: Vector2 = rock.face_normal(i)
		var before: Vector2 = (normal + rock.face_normal((i + count - 1) % count)).normalized()
		var after: Vector2 = (normal + rock.face_normal((i + 1) % count)).normalized()
		var steps := maxi(2, ceili(a.distance_to(b) / 5.0))
		for j in steps:
			var t := j / float(steps)
			var out := (before.lerp(normal, t * 2.0) if t < 0.5 else normal.lerp(after, t * 2.0 - 1.0)).normalized().rotated(rock.turn)
			var rim := a.lerp(b, t).rotated(rock.turn)
			# De adentro hacia afuera: bajo la roca, junto a la cara y donde se deshace.
			for ring: Vector2 in [Vector2(-0.3, 1.0), Vector2(0.3, 1.0), Vector2(1.0, 0.0)]:
				var p: Vector2 = view.river_beside(rock.at, rim + out * width * ring.x)
				var left: float = view.bank_y_at(p.x, view.FAR_EDGE)
				var right: float = view.bank_y_at(p.x, view.NEAR_EDGE)
				var beside: Vector2 = view.river_beside(rock.at, rim + out * width * 0.6)
				var flow: Vector2 = field.velocity(view, beside.x, beside.y) / ratio
				var head: float = -field.arriving.normalized().dot(out)
				var cover: float = field.bay_cover(beside)
				for other in field.rocks_near(beside.x):
					if other != rock:
						cover = maxf(cover, other.shelter(beside))
				var strength: float = size * smoothstep(0.0, 0.5, head) * smoothstep(0.1, 0.75, field.rush) * (1.0 - cover)
				if rock.slick > 0.0:
					strength *= 0.12
				if rock.pillow > 0.0:
					strength *= 1.0 - smoothstep(0.05, 0.3, field.struck.x)
				var world: Vector2 = view.river_point(p.x, p.y)
				points.append(view.iso(world, 0))
				ground.append(world)
				flow = pack(flow / TOP_SPEED)
				colors.append(Color(flow.x, flow.y, clampf(minf(p.y - left, right - p.y) / 160.0, 0.0, 1.0)))
				lines.append_array(PackedFloat32Array([1000.0, 0.0, 0.0, 0.0]))
				foam.append_array(PackedFloat32Array([strength * ring.y, 0.0, field.rush, 1.0]))
			columns += 1
	for column in columns:
		var here := first + column * 3
		var next := first + (column + 1) % columns * 3
		for ring in 2:
			indices.append_array(PackedInt32Array([here + ring, here + ring + 1, next + ring + 1, here + ring, next + ring + 1, next + ring]))


# El borde de reparo más cercano a un punto: distancia, cuánto se nota y su
# dirección en el suelo. Estelas de roca, eddies y bahía se marcan igual.
func eddyline(view, field, p: Vector2) -> Vector4:
	var best := {"distance": 1000.0, "strength": 0.0, "along": Vector2.RIGHT}
	var found: Array[Dictionary] = []
	for rock in field.rocks_near(p.x):
		found.append(rock.eddyline(p))
	for eddy in field.eddies:
		found.append(eddy.eddyline(p))
	if field.shelters:
		for bay in field.shelters.bays:
			found.append(bay.eddyline(p))
	for line in found:
		if not line.is_empty() and line.strength > 0.0 and absf(line.distance) < absf(best.distance):
			best = line
	var step: Vector2 = best.along
	var ahead: Vector2 = view.river_point(p.x + step.x, p.y + step.y) - view.river_point(p.x - step.x, p.y - step.y)
	ahead = ahead.normalized()
	return Vector4(best.distance, best.strength, ahead.x, ahead.y)


# El tramo se repite: cerca de la costura se dibuja también el vecino.
func draw_reaches(on: Node2D, pieces: Array, seen := 1.0) -> void:
	var view = get_parent()
	for reach: int in [-1, 0, 1] if Engine.is_editor_hint() else near_reaches:
		var origin: Vector2 = reach * view.river_point(view.reach_length, 0)
		var shift: Vector2 = view.iso(origin, 0)
		for piece: Array in pieces:
			if Engine.is_editor_hint() or sight.intersects(Rect2(piece[1].position + shift, piece[1].size)):
				on.draw_mesh(piece[0], null, Transform2D(0.0, shift), Color(1, 1, 1, seen))


func _draw() -> void:
	draw_reaches(self, bed)


func draw_stones() -> void:
	if bases: # Con el agua turbia del todo no se ve ninguna.
		draw_reaches(stones, pebbles, get_parent().water_clarity)
		draw_reaches(stones, bases)


func draw_skin() -> void:
	draw_reaches(layer, skin)
