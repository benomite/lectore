class_name PaintedFacets
extends RefCounted

var facets: Array[Array] = []


static func of(mesh: Mesh, surface: int) -> PaintedFacets:
	var read: PaintedFacets = PaintedFacets.new()
	var arrays: Array = mesh.surface_get_arrays(surface)
	var corners: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for i: int in range(0, corners.size(), 3):
		var facet: Array = []
		for corner: int in corners.slice(i, i + 3):
			facet.append({"spot": arrays[Mesh.ARRAY_VERTEX][corner], "normal": arrays[Mesh.ARRAY_NORMAL][corner], "paint": arrays[Mesh.ARRAY_TEX_UV][corner]})
		read.facets.append(facet)
	return read


static func cut_out(facet: Array, spots: Array, frame: Rect2, left_outside: Array[Array]) -> Array[Array]:
	var kept: Array = []
	for i: int in facet.size():
		var corner: Dictionary = (facet[i] as Dictionary).duplicate()
		corner["flat"] = Vector2(spots[i].x, spots[i].y)
		kept.append(corner)
	for edge: Array in [[Vector2.RIGHT, frame.position.x], [Vector2.LEFT, -frame.end.x], [Vector2.DOWN, frame.position.y], [Vector2.UP, -frame.end.y]]:
		left_outside.append_array(_fan(_side(kept, -edge[0], -edge[1])))
		kept = _side(kept, edge[0], edge[1])
	return _fan(kept)


func add_to(mesh: ArrayMesh, material: Material) -> void:
	if facets.is_empty():
		return
	var brush: SurfaceTool = SurfaceTool.new()
	brush.begin(Mesh.PRIMITIVE_TRIANGLES)
	for facet: Array in facets:
		for corner: Dictionary in facet:
			brush.set_normal(corner["normal"])
			brush.set_uv(corner["paint"])
			brush.add_vertex(corner["spot"])
	brush.index()
	brush.set_material(material)
	brush.commit(mesh)


static func _side(polygon: Array, toward: Vector2, from: float) -> Array:
	var kept: Array = []
	for i: int in polygon.size():
		var here: Dictionary = polygon[i]
		var next: Dictionary = polygon[(i + 1) % polygon.size()]
		var here_past: float = toward.dot(here["flat"]) - from
		var next_past: float = toward.dot(next["flat"]) - from
		if here_past >= 0.0:
			kept.append(here)
		if here_past * next_past < 0.0:
			kept.append(_between(here, next, here_past / (here_past - next_past)))
	return kept


static func _between(here: Dictionary, next: Dictionary, share: float) -> Dictionary:
	var middle: Dictionary = {}
	for what: String in here:
		middle[what] = lerp(here[what], next[what], share)
	return middle


static func _fan(polygon: Array) -> Array[Array]:
	var fan: Array[Array] = []
	for i: int in range(1, polygon.size() - 1):
		fan.append([polygon[0], polygon[i], polygon[i + 1]])
	return fan
