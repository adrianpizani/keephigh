@tool
extends RefCounted

# Dibuja la parte de cada roca que queda bajo el agua, entre el fondo y la piel
# del río. La forma la da `river_rock_solid.gd`; acá se busca hasta dónde baja.
# Cuánto se ve lo dice `water_clarity`, en `river_view.gd`.
const Solid := preload("res://scenes/river_rock_solid.gd")
const VISIBLE := 0.52 # Cuánto se ve la piedra apenas entra al agua, en agua clara.
const FADE := 30.0 # Hondura en la que se pierde.
var sections := {} # Orillas y franja profunda, por tramo corto.


func depth_at(view, p: Vector2) -> float:
	var key := roundi(p.x / 6.0)
	if not sections.has(key):
		var s := clampf(key * 6.0, 0.0, view.reach_length - 0.01)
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


# Baja por la cara hasta tocar el fondo.
func dive(view, rock, column: Array) -> float:
	var solid: Solid = rock.solid_in(view)
	var depth := 0.0
	while depth < view.Bed.DEPTH[-1]:
		depth += Solid.DIVE
		var offset := place(solid, column, depth)
		var floor_depth := depth_at(view, view.river_beside(rock.at, offset))
		if floor_depth <= depth:
			return maxf(floor_depth, depth - Solid.DIVE)
	return view.Bed.DEPTH[-1]


func build(view, rocks: Array) -> ArrayMesh:
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	var sorted := []
	for rock in rocks: # De un montón, cada piedra.
		sorted.append_array(rock.stones if rock.stones else [rock])
	sorted.sort_custom(func(a, b): return view.flat(view.river_point(a.at.x, a.at.y), 0).y < view.flat(view.river_point(b.at.x, b.at.y), 0).y)
	for rock in sorted:
		if rock.perched > 0.0:
			continue
		add_rock(view, rock, points, colors)
		if rock.flush:
			add_top(view, rock, points, colors)
	return Solid.to_mesh(points, colors)


func add_rock(view, rock, points: PackedVector2Array, colors: PackedColorArray) -> void:
	var solid: Solid = rock.solid_in(view)
	var center: Vector2 = view.iso(view.river_point(rock.at.x, rock.at.y), 0)
	var downs := columns(solid)
	var count := downs.size()
	var front := solid.facing(view)
	var ends := PackedFloat32Array()
	ends.resize(count)
	ends.fill(-1.0)
	for i in count:
		var next := (i + 1) % count
		# Sólo las caras que miran a la cámara.
		if (view.flat(place(solid, downs[i], 0.0), 0).x - view.flat(place(solid, downs[next], 0.0), 0).x) * front <= 0.0:
			continue
		for k: int in [i, next]:
			if ends[k] < 0.0:
				ends[k] = dive(view, rock, downs[k])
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
					var depth := clampf(lerpf(from, to, (half + spot[1]) * 0.5), minf(rock.cover, end), end)
					tallest = maxf(tallest, end - minf(end, lerpf(from, to, half * 0.5)))
					quad.append(center + view.flat(place(solid, down, depth), -depth))
					shades.append(through_water(view, view.Bed.WATER.lerp(tint, veil(rock)), depth))
				if tallest <= 0.0:
					break
				for k: int in [0, 1, 2, 0, 2, 3]:
					points.append(quad[k])
					colors.append(shades[k])


# La cara de arriba de una roca tapada: cuanta más agua encima, menos se ve.
func add_top(view, rock, points: PackedVector2Array, colors: PackedColorArray) -> void:
	var solid: Solid = rock.solid_in(view)
	var center: Vector2 = view.iso(view.river_point(rock.at.x, rock.at.y), 0)
	var count := solid.edges.size()
	var peak: Vector2 = Vector2.from_angle(rock.at.x) * rock.radius * 0.25 # Cada una, su arista.
	for i in count:
		var a: Vector2 = solid.section(i, -rock.cover)
		var b: Vector2 = solid.section((i + 1) % count, -rock.cover)
		var light := 0.8 + 0.2 * roundf((a + b).normalized().dot(Vector2.from_angle(-1.3)))
		for p: Vector2 in [peak, a, b]:
			points.append(center + view.flat(p, -rock.cover))
			colors.append(view.Bed.WATER.lerp(Solid.stone(light), 0.62 * view.water_clarity * veil(rock)))


# Una roca del todo tapada se ve más apagada, de la cima al fondo.
static func veil(rock) -> float:
	return exp(-rock.cover / 5.0)


# Cuanto más hondo, más se parece al agua; en agua turbia se pierde enseguida.
static func through_water(view, tint: Color, depth: float) -> Color:
	var clear: float = view.water_clarity * exp(-depth / FADE / maxf(0.05, view.water_clarity))
	return view.Bed.WATER.lerp(tint, VISIBLE * clear)
