@tool
extends RefCounted

# Una malla de todo el río, cortada en pedazos para dibujar sólo los que ve la cámara. Los
# pedazos respetan el orden de la malla: dibujados todos, se ven igual que ella.
const SPAN := 500.0 # Lado máximo de un pedazo, en pantalla.


# Cada pedazo es `[malla, lugar que ocupa]`. `skip` deja afuera los triángulos que empiezan
# en un vértice para el que devuelve verdadero.
static func cut(mesh: ArrayMesh, skip := Callable()) -> Array:
	var pieces := []
	if not mesh:
		return pieces
	var arrays := mesh.surface_get_arrays(0)
	var points: PackedVector2Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] else PackedInt32Array(range(points.size()))
	var kept := PackedInt32Array()
	var low := Vector2.INF
	var high := -Vector2.INF
	for k in range(0, indices.size(), 3):
		var first := indices[k]
		if skip.is_valid() and skip.call(arrays, first):
			continue
		var p := points[first]
		var least := low.min(p)
		var most := high.max(p)
		if most.x - least.x > SPAN or most.y - least.y > SPAN:
			pieces.append(piece(mesh, arrays, kept))
			kept = PackedInt32Array()
			least = p
			most = p
		low = least
		high = most
		kept.append(first)
		kept.append(indices[k + 1])
		kept.append(indices[k + 2])
	if not kept.is_empty():
		pieces.append(piece(mesh, arrays, kept))
	return pieces


# Los vértices de un pedazo están casi juntos en la malla: se copia todo ese tramo.
static func piece(mesh: ArrayMesh, arrays: Array, indices: PackedInt32Array) -> Array:
	var order := indices.duplicate()
	order.sort()
	var from := order[0]
	var to := order[-1] + 1
	var total: int = arrays[Mesh.ARRAY_VERTEX].size()
	var part := []
	part.resize(Mesh.ARRAY_MAX)
	for kind in Mesh.ARRAY_MAX:
		if kind != Mesh.ARRAY_INDEX and arrays[kind] != null:
			var each: int = arrays[kind].size() / total
			part[kind] = arrays[kind].slice(from * each, to * each)
	for k in indices.size():
		indices[k] -= from
	part[Mesh.ARRAY_INDEX] = indices
	var custom := (Mesh.ARRAY_FORMAT_CUSTOM_MASK << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_FORMAT_CUSTOM_MASK << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, part, [], {}, mesh.surface_get_format(0) & custom)
	var box := made.get_aabb()
	return [made, Rect2(box.position.x, box.position.y, box.size.x, box.size.y)]
