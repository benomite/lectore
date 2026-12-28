class_name ShapedPlaceSet
extends PlaceSet

const MEADOW_SIZE: Vector3 = Vector3(40, 0.2, 21)
const MEADOW_CENTER: Vector3 = Vector3(0, -0.1, -4.0)
const FENCE_POST: Color = Color("#9C7550")
const FENCE_RAIL: Color = Color("#6E5238")
const HEN_WHITE: Color = Color("#F4ECDD")
const HEN_BROWN: Color = Color("#B8693A")
const COMB: Color = Color("#D3392F")


func _lay_meadow() -> MeshInstance3D:
	_add_sky()
	return _paint(_add_part(self, "Floor", _box(MEADOW_SIZE), MEADOW_CENTER, floor_color), PaintedFace.GROUND, GRASS)


func _add_part(parent: Node3D, part_name: String, mesh: Mesh, at: Vector3, color: Color, rotation_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.name = part_name
	piece.mesh = mesh
	piece.material_override = _material(color)
	piece.position = at
	piece.rotation_degrees = rotation_deg
	parent.add_child(piece)
	return piece


func _add_painted(parent: Node3D, part_name: String, mesh: Mesh, at: Vector3, kind: StringName, tint: Color, painting: Texture2D = null, rotation_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var piece: MeshInstance3D = _add_part(parent, part_name, mesh, at, tint, rotation_deg)
	piece.material_override = _tinted(kind, tint, painting)
	return piece


func _tinted(kind: StringName, tint: Color, painting: Texture2D = null) -> ShaderMaterial:
	var material: ShaderMaterial = PaintedFace.material(kind, painting)
	material.set_shader_parameter(&"tint", tint)
	return material


func _build_fence(from_x: float, posts: int, z: float) -> Node3D:
	var fence := Node3D.new()
	fence.name = "Fence"
	add_child(fence)
	for i: int in posts:
		_paint(_add_part(fence, "Post%d" % i, _box(Vector3(0.14, 1.1, 0.1)), Vector3(from_x + i, 0.55, z), FENCE_POST), PaintedFace.WALL, PLANKS)
	var rail_length: float = posts - 1 + 0.2
	var rail_x: float = from_x + (posts - 1) * 0.5
	_paint(_add_part(fence, "RailTop", _box(Vector3(rail_length, 0.1, 0.06)), Vector3(rail_x, 0.9, z + 0.08), FENCE_RAIL), PaintedFace.WALL, PLANKS)
	_paint(_add_part(fence, "RailLow", _box(Vector3(rail_length, 0.1, 0.06)), Vector3(rail_x, 0.4, z + 0.08), FENCE_RAIL), PaintedFace.WALL, PLANKS)
	return fence


func _build_hen(hen_name: String, at: Vector3, yaw_degrees: float, color: Color) -> void:
	var hen := Node3D.new()
	hen.name = hen_name
	hen.position = at
	hen.rotation_degrees = Vector3(0, yaw_degrees, 0)
	add_child(hen)
	var body: MeshInstance3D = _add_painted(hen, "Body", _sphere(0.3), Vector3(0, 0.38, 0), PaintedFace.WALL, color)
	body.scale = Vector3(0.9, 0.9, 1.2)
	_add_painted(hen, "Tail", _box(Vector3(0.1, 0.3, 0.22)), Vector3(0, 0.55, -0.34), PaintedFace.WALL, color, null, Vector3(30, 0, 0))
	_add_painted(hen, "Head", _sphere(0.14), Vector3(0, 0.72, 0.28), PaintedFace.WALL, color)
	_add_painted(hen, "Comb", _box(Vector3(0.04, 0.1, 0.12)), Vector3(0, 0.88, 0.28), PaintedFace.WALL, COMB)
	_add_painted(hen, "Beak", _cyl(0.0, 0.05, 0.12), Vector3(0, 0.7, 0.42), PaintedFace.WALL, Palette.OCHRE, null, Vector3(90, 0, 0))
	_add_painted(hen, "LegLeft", _cyl(0.015, 0.015, 0.2), Vector3(-0.08, 0.1, 0.02), PaintedFace.WALL, Palette.OCHRE)
	_add_painted(hen, "LegRight", _cyl(0.015, 0.015, 0.2), Vector3(0.08, 0.1, 0.02), PaintedFace.WALL, Palette.OCHRE)


func _box(size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh


func _cyl(top: float, bottom: float, height: float) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	return mesh


func _sphere(radius: float) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	return mesh


func _prism(size: Vector3) -> PrismMesh:
	var mesh := PrismMesh.new()
	mesh.size = size
	return mesh


func _torus(inner: float, outer: float) -> TorusMesh:
	var mesh := TorusMesh.new()
	mesh.inner_radius = inner
	mesh.outer_radius = outer
	return mesh
