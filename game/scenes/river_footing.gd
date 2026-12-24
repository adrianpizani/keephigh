extends RefCounted

# Vista de prueba (tecla L): dónde toca el lecho cada roca.
# Blanco, el contorno a flor de agua. En color, su huella en el fondo según la
# terraza. Las líneas finas unen los dos. No cambia el agua ni los choques.
const LEVEL_COLORS := [Color("#ffe08a"), Color("#ffe08a"), Color("#ff9f45"), Color("#ff5d8f")]
const Sunken := preload("res://scenes/river_rock_sunken.gd")
var sunken := Sunken.new()
var cached := {}


func draw(view, rock, origin: Vector2) -> void:
	if not cached.has(rock):
		cached[rock] = measure(view, rock)
	var found: Dictionary = cached[rock]
	view.draw_set_transform(view.iso(origin, 0))
	view.draw_multiline(found.drops, Color(1, 1, 1, 0.45), 1.0)
	view.draw_polyline(found.rim, Color(1, 1, 1, 0.9), 1.5, true)
	view.draw_polyline_colors(found.base, found.colors, 2.5, true)
	view.draw_set_transform(Vector2.ZERO)


# Contorno a flor de agua, huella en el fondo y aristas, con la misma base que se
# dibuja. Entre dos terrazas cada parte llega a su propio fondo.
func measure(view, rock) -> Dictionary:
	var rim := PackedVector2Array()
	var foot := PackedVector2Array()
	var colors := PackedColorArray()
	var drops := PackedVector2Array()
	var levels := {}
	var center: Vector2 = view.river_point(rock.at.x, rock.at.y)
	var solid = rock.solid_in(view)
	var columns := Sunken.columns(solid)
	for i in columns.size():
		var column: Array = columns[i]
		var depth := sunken.dive(view, rock, column, false)
		var level := 1
		while level < 3 and view.Bed.DEPTH[level] < depth - 0.01:
			level += 1
		levels[level] = true
		var top: Vector2 = view.iso(center + Sunken.place(solid, column, 0.0), 0)
		rim.append(top)
		foot.append(view.iso(center + Sunken.place(solid, column, depth), -depth))
		colors.append(LEVEL_COLORS[level])
		if column[2] == 0.0 and (not rock.rounded or i % 3 == 0):
			drops.append_array(PackedVector2Array([top, foot[-1]]))
	rim.append(rim[0])
	foot.append(foot[0])
	colors.append(colors[0])
	return {"rim": rim, "base": foot, "colors": colors, "drops": drops, "levels": levels.keys()}
