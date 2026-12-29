@tool
extends RefCounted

# El fondo que se alcanza a ver en la primera terraza, la somera: arena y pocas
# piedras hundidas, con volumen. Es sólo dibujo; no se chocan ni mueven el agua.
const Solid := preload("res://scenes/river_rock_solid.gd")
const SIGHT := 0.47 # Cuánto se ve una piedra junto a la orilla, en agua clara.
const COVER := 2.0 # Agua sobre la más alta.


# La primera terraza, desde cada orilla. Es angosta donde el canal pasa pegado y ancha
# del lado de adentro de las curvas: el fondo muestra por dónde conviene pasar.
static func build_sand(view) -> ArrayMesh:
	const LANES := 7
	var points := PackedVector2Array()
	var ground := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var sections := []
	var count := ceili(view.reach_length / 14.0)
	for i in count + 1:
		sections.append(view.reach_length * i / count)
	sections.append_array(view.slope.breaks())
	sections.sort()
	for i in sections.size():
		var at := minf(sections[i], view.reach_length - 0.01)
		var left: float = view.bank_y_at(at, view.FAR_EDGE)
		var right: float = view.bank_y_at(at, view.NEAR_EDGE)
		var band: Vector2 = view.Bed.deep_band(view, at, left, right)
		for side in 2:
			var bank := left if side == 0 else right
			var deep: float = lerpf(bank, band[side], view.Bed.MID_START)
			for lane in LANES:
				var t := lane / float(LANES - 1)
				var y := lerpf(bank, deep, t * 1.3)
				var p: Vector2 = view.river_point(view.slope.warp(sections[i], y), y)
				points.append(view.iso(p, 0))
				ground.append(p)
				colors.append(Color(t, minf(1.0, absf(deep - bank) / 160.0), 0.0))
				if i > 0 and lane > 0:
					var k := points.size() - 1
					var row := LANES * 2
					indices.append_array(PackedInt32Array([k - row - 1, k - row, k, k - row - 1, k, k - 1]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = ground
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


# Una piedra grande cada tanto, casi siempre con algunas chicas al lado.
static func build_stones(view) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 731
	var found := [] # [lugar en el río, radio, cuánto se ve]
	for side in 2:
		var s := 30.0
		while s < view.reach_length - 40.0:
			s += rng.randf_range(45.0, 150.0)
			var size := lerpf(13.0, 25.0, rng.randf())
			var middle := Vector2(s, rng.randf())
			for k in 1 + rng.randi() % 4:
				var radius := size if k == 0 else size * rng.randf_range(0.28, 0.6)
				var turn := rng.randf_range(-PI, PI)
				var left: float = view.bank_y_at(s, view.FAR_EDGE)
				var right: float = view.bank_y_at(s, view.NEAR_EDGE)
				var bank := left if side == 0 else right
				var deep: float = lerpf(bank, view.Bed.deep_band(view, s, left, right)[side], view.Bed.MID_START)
				var wide := absf(deep - bank)
				var at := Vector2(s, lerpf(bank, deep, middle.y))
				if k > 0:
					at += Vector2.from_angle(turn) * (size + radius) * rng.randf_range(1.0, 1.25)
				var away := absf(at.y - bank)
				if at.x > view.reach_length - 30.0 or wide < 40.0 or away < radius + 8.0 or away > wide or not view.clear_of_rocks(at, radius + 6.0):
					continue
				# Sobre un escalón quedaría partida.
				if absf(view.slope.level(at.x - radius, at.y) - view.slope.level(at.x + radius, at.y)) > 1.5:
					continue
				if found.any(func(other): return other[0].distance_to(at) < other[1] + radius):
					continue
				found.append([at, radius, 1.0 - smoothstep(0.35, 1.1, away / wide)])
	var depth := func(entry): return view.flat(view.river_point(entry[0].x, entry[0].y), 0).y
	found.sort_custom(func(a, b): return depth.call(a) < depth.call(b))
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	for entry: Array in found:
		add_stone(view, entry, rng, points, colors)
	return Solid.to_mesh(points, colors)


static func add_stone(view, entry: Array, rng: RandomNumberGenerator, points: PackedVector2Array, colors: PackedColorArray) -> void:
	var at: Vector2 = entry[0]
	var radius: float = entry[1]
	var seen: float = SIGHT * entry[2]
	var center: Vector2 = view.iso(view.river_point(at.x, at.y), 0)
	var tall := radius * rng.randf_range(0.5, 0.75)
	var base := -COVER - tall
	var count := 6 + rng.randi() % 3
	var spin := rng.randf_range(-PI, PI)
	var long := rng.randf_range(0.68, 0.95)
	var lean := Vector2.from_angle(rng.randf_range(-PI, PI)) * radius * 0.12
	var rings := [[], [], []]
	for i in count:
		var p := Vector2.from_angle(TAU * (i + rng.randf_range(-0.25, 0.25)) / count) * Vector2(radius, radius * long)
		p = p.rotated(spin)
		var parts := [1.0, rng.randf_range(0.78, 0.9), rng.randf_range(0.38, 0.55)]
		var heights := [0.0, rng.randf_range(0.45, 0.62), rng.randf_range(0.92, 1.0)]
		for k in 3:
			rings[k].append(Vector3(p.x * parts[k] + lean.x * heights[k], p.y * parts[k] + lean.y * heights[k], base + tall * heights[k]))
	var screen := func(p: Vector3) -> Vector2: return center + view.flat(Vector2(p.x, p.y), p.z)
	# Apoyo: una sombra apenas más grande que la piedra.
	var shade := PackedVector2Array()
	for p: Vector3 in rings[0]:
		shade.append(screen.call(Vector3(p.x * 1.14 + 1.5, p.y * 1.14 + 1.5, base)))
	add_fan(points, colors, shade, Color(0.10, 0.24, 0.26, 0.28 * entry[2]))
	var top := PackedVector2Array()
	for p: Vector3 in rings[2]:
		top.append(screen.call(p))
	var front := signf(Solid.area(top))
	for k in 2:
		for i in count:
			var next := (i + 1) % count
			var face: Array = [rings[k][i], rings[k][next], rings[k + 1][next], rings[k + 1][i]]
			var quad := PackedVector2Array()
			for p: Vector3 in face:
				quad.append(screen.call(p))
			if Solid.area(quad) * front <= 0.0:
				continue
			var normal: Vector3 = (face[1] - face[0]).cross(face[3] - face[0]).normalized()
			if normal.z < 0.0:
				normal = -normal
			var side := (1.0 + Vector2(normal.x, normal.y).normalized().dot(Vector2.from_angle(-1.3))) * 0.5
			# Lo de abajo tiene más agua encima.
			add_fan(points, colors, quad, Color(Solid.stone(lerpf(side * 0.8, 1.0, normal.z)), seen * (0.78 if k == 0 else 0.92)))
	add_fan(points, colors, top, Color(Solid.stone(1.0), seen))


static func add_fan(points: PackedVector2Array, colors: PackedColorArray, shape: PackedVector2Array, tint: Color) -> void:
	for i in range(1, shape.size() - 1):
		for k: int in [0, i, i + 1]:
			points.append(shape[k])
			colors.append(tint)
