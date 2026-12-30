class_name BirdFeathers
extends RefCounted

const SECONDARIES: int = 6
const PRIMARIES: int = 8
const COVERTS: int = 6
const PIECES: int = 4
const CAMBER: float = 0.09
const LAYER: float = 0.006


static func of_the_forearm(side: float, plumage: Dictionary) -> ArrayMesh:
	var feathers: SurfaceTool = _begun()
	for i: int in SECONDARIES:
		var along: float = float(i) / (SECONDARIES - 1)
		_add_feather(feathers, side, Vector3(along * BirdWings.FOREARM, along * LAYER, 0.02), lerpf(-0.12, 0.1, along), Vector2(0.15, 0.44), plumage["long_feathers"])
	for i: int in COVERTS:
		var along: float = float(i) / (COVERTS - 1)
		_add_feather(feathers, side, Vector3(along * BirdWings.FOREARM, 0.03 + along * LAYER, 0.07), lerpf(-0.1, 0.12, along), Vector2(0.13, 0.26), plumage["short_feathers"])
	return feathers.commit()


static func of_the_hand(side: float, plumage: Dictionary) -> ArrayMesh:
	var feathers: SurfaceTool = _begun()
	for i: int in PRIMARIES:
		var along: float = float(i) / (PRIMARIES - 1)
		_add_feather(feathers, side, Vector3(along * 0.13, along * LAYER, 0.02 + along * 0.03), lerpf(0.12, 1.25, along), Vector2(0.13, lerpf(0.46, 0.6, sin(along * PI * 0.8))), plumage["long_feathers"])
	for i: int in COVERTS:
		var along: float = float(i) / (COVERTS - 1)
		_add_feather(feathers, side, Vector3(along * 0.12, 0.03 + along * LAYER, 0.07), lerpf(0.12, 1.3, along), Vector2(0.12, 0.26), plumage["short_feathers"])
	return feathers.commit()


static func _begun() -> SurfaceTool:
	var feathers: SurfaceTool = SurfaceTool.new()
	feathers.begin(Mesh.PRIMITIVE_TRIANGLES)
	return feathers


static func _add_feather(feathers: SurfaceTool, side: float, root: Vector3, spread: float, size: Vector2, tint: Color) -> void:
	var way: Vector3 = Vector3(sin(spread) * side, 0.0, -cos(spread))
	var across: Vector3 = way.cross(Vector3.UP) * size.x * 0.5
	var from: Vector3 = Vector3(root.x * side, root.y, root.z)
	for piece: int in PIECES:
		var near: float = float(piece) / PIECES
		var far: float = float(piece + 1) / PIECES
		var low: Vector3 = from + way * size.y * near + Vector3.DOWN * CAMBER * near * near
		var high: Vector3 = from + way * size.y * far + Vector3.DOWN * CAMBER * far * far
		for corner: Array in [
			[low - across, Vector2(0.0, 1.0 - near)], [high - across, Vector2(0.0, 1.0 - far)], [high + across, Vector2(1.0, 1.0 - far)],
			[low - across, Vector2(0.0, 1.0 - near)], [high + across, Vector2(1.0, 1.0 - far)], [low + across, Vector2(1.0, 1.0 - near)],
		]:
			feathers.set_color(tint)
			feathers.set_normal(Vector3.UP)
			feathers.set_uv(corner[1])
			feathers.add_vertex(corner[0])
