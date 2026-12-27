class_name ShapedPlaceSet
extends PlaceSet

const MEADOW_SIZE: Vector3 = Vector3(40, 0.2, 21)
const MEADOW_CENTER: Vector3 = Vector3(0, -0.1, -4.0)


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


func _tinted(kind: StringName, tint: Color) -> ShaderMaterial:
	var material: ShaderMaterial = PaintedFace.material(kind)
	material.set_shader_parameter(&"tint", tint)
	return material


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
