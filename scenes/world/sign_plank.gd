class_name SignPlank
extends RefCounted

const POINT: float = 0.3
const WAVER: float = 0.018
const STEP: float = 0.3
const NO_POINT: int = 0


static func cut(size: Vector3, pointing: int, grain: int) -> ArrayMesh:
	var chance: RandomNumberGenerator = RandomNumberGenerator.new()
	chance.seed = grain
	var outline: PackedVector2Array = _outline(size, pointing, chance)
	var plank: SurfaceTool = SurfaceTool.new()
	plank.begin(Mesh.PRIMITIVE_TRIANGLES)
	for face: float in [1.0, -1.0]:
		_add_face(plank, outline, size.z * 0.5 * face, face)
	_add_rim(plank, outline, size.z * 0.5)
	return plank.commit()


static func front(size: Vector3, pointing: int, grain: int) -> ArrayMesh:
	var chance: RandomNumberGenerator = RandomNumberGenerator.new()
	chance.seed = grain
	var face: SurfaceTool = SurfaceTool.new()
	face.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_face(face, _outline(size, pointing, chance), 0.0, 1.0)
	return face.commit()


static func _outline(size: Vector3, pointing: int, chance: RandomNumberGenerator) -> PackedVector2Array:
	var half: Vector2 = Vector2(size.x, size.y) * 0.5
	var outline: PackedVector2Array = PackedVector2Array()
	var steps: int = ceili(size.x / STEP)
	for i: int in steps + 1:
		outline.append(Vector2(lerpf(-half.x, half.x, float(i) / steps), half.y - chance.randf() * WAVER))
	if pointing > NO_POINT:
		outline.append(Vector2(half.x + POINT, 0.0))
	for i: int in steps + 1:
		outline.append(Vector2(lerpf(half.x, -half.x, float(i) / steps), -half.y + chance.randf() * WAVER))
	if pointing < NO_POINT:
		outline.append(Vector2(-half.x - POINT, 0.0))
	return outline


static func _add_face(plank: SurfaceTool, outline: PackedVector2Array, depth: float, face: float) -> void:
	var corners: PackedInt32Array = Geometry2D.triangulate_polygon(outline)
	for triangle: int in corners.size() / 3:
		var points: Array[Vector2] = []
		for corner: int in 3:
			points.append(outline[corners[triangle * 3 + corner]])
		if ((points[1] - points[0]).cross(points[2] - points[0]) > 0.0) == (face > 0.0):
			points.reverse()
		for point: Vector2 in points:
			plank.set_normal(Vector3.BACK * face)
			plank.add_vertex(Vector3(point.x, point.y, depth))


static func _add_rim(plank: SurfaceTool, outline: PackedVector2Array, half_depth: float) -> void:
	for i: int in outline.size():
		var from: Vector2 = outline[i]
		var to: Vector2 = outline[(i + 1) % outline.size()]
		var along: Vector2 = to - from
		plank.set_normal(Vector3(-along.y, along.x, 0.0).normalized())
		for corner: Vector3 in [
			Vector3(from.x, from.y, half_depth), Vector3(from.x, from.y, -half_depth), Vector3(to.x, to.y, -half_depth),
			Vector3(from.x, from.y, half_depth), Vector3(to.x, to.y, -half_depth), Vector3(to.x, to.y, half_depth),
		]:
			plank.add_vertex(corner)
