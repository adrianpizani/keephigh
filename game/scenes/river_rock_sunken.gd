@tool
extends RefCounted

# Dibuja la parte de cada roca que queda bajo el agua, entre el fondo y la piel
# del río. La forma la da `river_rock_solid.gd`; acá se busca hasta dónde baja.
const Solid := preload("res://scenes/river_rock_solid.gd")
const VISIBLE := 0.52 # Cuánto se ve la piedra apenas entra al agua, en agua clara.
const FADE := 30.0 # Hondura en la que se pierde.
var sections := {} # Orillas y franja profunda, por tramo corto.


func depth_at(view, p: Vector2) -> float:
	var key := roundi(p.x / 6.0)
	if not sections.has(key):
		var s := clampf(key * 6.0, 0.0, view.REACH_LENGTH - 0.01)
		var left: float = view.bank_y_at(s, view.FAR_EDGE)
		var right: float = view.bank_y_at(s, view.NEAR_EDGE)
		sections[key] = [left, right, view.Bed.deep_band(view, s, left, right)]
	var found: Array = sections[key]
	return view.Bed.section_depth(p.y, found[0], found[1], found[2])


# Bajadas entre esquinas: [esquina, siguiente, cuánto hay entre las dos].
static func columns(solid: Solid) -> Array:
	var found := []
	var count := solid.edges.size()
	for i in count:
		var next := (i + 1) % count
		var a: Vector2 = solid.edges[i][solid.surface_ring][0]
		var b: Vector2 = solid.edges[next][solid.surface_ring][0]
		var steps := maxi(1, ceili(a.distance_to(b) / Solid.COLUMN))
		for j in steps:
			found.append([i, next, j / float(steps)])
	return found


static func place(solid: Solid, column: Array, depth: float) -> Vector2:
	return solid.section(column[0], -depth).lerp(solid.section(column[1], -depth), column[2])


# Baja por la cara hasta tocar el fondo. Con `seen`, termina antes si una terraza
# más alta, entre la roca y la cámara, tapa lo que sigue.
func dive(view, rock, column: Array, seen: bool) -> float:
	var solid: Solid = rock.solid_in(view)
	var depth := 0.0
	while depth < view.Bed.DEPTH[-1]:
		depth += Solid.DIVE
		var offset := place(solid, column, depth)
		var floor_depth := depth_at(view, rock.at + view.river_rate(rock.at, offset))
		if floor_depth <= depth:
			return maxf(floor_depth, depth - Solid.DIVE)
		if seen:
			for level: float in view.Bed.DEPTH:
				if level >= depth:
					break
				var nearer := offset + Vector2.ONE * (depth - level + 0.5)
				if depth_at(view, rock.at + view.river_rate(rock.at, nearer)) <= level:
					return depth - Solid.DIVE
	return view.Bed.DEPTH[-1]


func build(view, rocks: Array) -> ArrayMesh:
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	var sorted := rocks.duplicate()
	sorted.sort_custom(func(a, b): return view.iso(view.river_point(a.at.x, a.at.y), 0).y < view.iso(view.river_point(b.at.x, b.at.y), 0).y)
	for rock in sorted:
		add_rock(view, rock, points, colors)
	return Solid.to_mesh(points, colors)


func add_rock(view, rock, points: PackedVector2Array, colors: PackedColorArray) -> void:
	var solid: Solid = rock.solid_in(view)
	var center: Vector2 = view.river_point(rock.at.x, rock.at.y)
	var downs := columns(solid)
	var count := downs.size()
	var front := solid.facing(view)
	var ends := PackedFloat32Array()
	ends.resize(count)
	ends.fill(-1.0)
	for i in count:
		var next := (i + 1) % count
		# Sólo las caras que miran a la cámara.
		if (view.iso(place(solid, downs[i], 0.0), 0).x - view.iso(place(solid, downs[next], 0.0), 0).x) * front <= 0.0:
			continue
		for k: int in [i, next]:
			if ends[k] < 0.0:
				ends[k] = dive(view, rock, downs[k], true)
		var corner: int = downs[i][0]
		var after: int = downs[i][1]
		for ring in range(solid.surface_ring, solid.edges[corner].size() - 1):
			var tint := solid.facet(corner, ring)
			# Cada franja en dos, para que el agua la apague de a poco.
			for half in 2:
				var quad := PackedVector2Array()
				var shades := PackedColorArray()
				var tallest := 0.0
				for spot: Array in [[i, 1.0], [next, 1.0], [next, 0.0], [i, 0.0]]:
					var down: Array = downs[spot[0]]
					# `next` puede ser la esquina siguiente: medirla sobre esta misma cara.
					var t: float = down[2] if down[0] == corner else 1.0
					var from: float = -lerpf(solid.edges[corner][ring][1], solid.edges[after][ring][1], t)
					var to: float = -lerpf(solid.edges[corner][ring + 1][1], solid.edges[after][ring + 1][1], t)
					var end: float = ends[spot[0]]
					var depth := minf(end, lerpf(from, to, (half + spot[1]) * 0.5))
					tallest = maxf(tallest, end - minf(end, lerpf(from, to, half * 0.5)))
					quad.append(view.iso(center + place(solid, down, depth), -depth))
					shades.append(through_water(view, tint, depth, end))
				if tallest <= 0.0:
					break
				for k: int in [0, 1, 2, 0, 2, 3]:
					points.append(quad[k])
					colors.append(shades[k])


# Cuanto más hondo, más se parece al agua; en agua turbia se pierde enseguida.
static func through_water(view, tint: Color, depth: float, end: float) -> Color:
	var level := 1
	while level < view.Bed.DEPTH.size() - 1 and view.Bed.DEPTH[level] < end:
		level += 1
	var clear: float = view.water_clarity * exp(-depth / FADE / maxf(0.05, view.water_clarity))
	return view.Bed.tone(level, view.water_clarity).lerp(tint, VISIBLE * clear)
