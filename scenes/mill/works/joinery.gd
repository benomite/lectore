class_name Joinery
extends RefCounted

const WOOD: Texture2D = preload("res://assets/art/faces/wall_wood_v1.png")
const STONE: Texture2D = preload("res://assets/art/faces/wall_stone_v1.png")
const PLASTER: Texture2D = preload("res://assets/art/faces/wall_plaster_v1.png")
const SHINGLES: Texture2D = preload("res://assets/art/faces/roof_shingles_v1.png")
const OAK: Color = Color(0.86, 0.66, 0.5)
const DARK_OAK: Color = Color(0.74, 0.55, 0.42)
const PALE_WOOD: Color = Color(1.0, 0.84, 0.68)
const IRON: Color = Color(0.42, 0.42, 0.5)
const CREAM: Color = Color(1.0, 0.97, 0.9)

var _brush: SurfaceTool = SurfaceTool.new()
var _paint: ShaderMaterial
var _has_veins: bool = false


static func of(painting: Texture2D, tint: Color, tile: float = 1.4) -> Joinery:
	var work: Joinery = Joinery.new()
	work._paint = PaintedFace.material(PaintedFace.WALL, painting, tile)
	work._paint.set_shader_parameter(&"tint", tint)
	work._paint.set_shader_parameter(&"painted_on_the_model", true)
	work._has_veins = painting == WOOD
	work._paint.set_shader_parameter(&"painted_along_the_grain", work._has_veins)
	return work


func board(size: Vector3, at: Vector3, turn: Vector3 = Vector3.ZERO) -> Joinery:
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	return piece(box, Transform3D(Basis.from_euler(turn), at))


func beam(from: Vector3, to: Vector3, thickness: float) -> Joinery:
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3(thickness, from.distance_to(to), thickness)
	return piece(box, _along(from, to))


func pole(from: Vector3, to: Vector3, radius: float, thin: float = -1.0) -> Joinery:
	var rod: CylinderMesh = CylinderMesh.new()
	rod.bottom_radius = radius
	rod.top_radius = radius if thin < 0.0 else thin
	rod.height = from.distance_to(to)
	rod.radial_segments = 14
	rod.rings = 1
	return piece(rod, _along(from, to))


func piece(mesh: Mesh, placed: Transform3D) -> Joinery:
	_brush.append_from(_veined(mesh) if _has_veins else mesh, 0, placed)
	return self


func built(piece_name: String) -> MeshInstance3D:
	_brush.set_material(_paint)
	var made: MeshInstance3D = MeshInstance3D.new()
	made.name = piece_name
	made.mesh = _brush.commit()
	return made


static func _veined(mesh: Mesh) -> ArrayMesh:
	var arrays: Array = mesh.surface_get_arrays(0)
	var corners: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var facing: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var around: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var veins := PackedVector2Array()
	var length: int = Vector3.AXIS_Y if mesh is CylinderMesh else mesh.get_aabb().get_longest_axis_index()
	for i: int in corners.size():
		if mesh is CylinderMesh and absf(facing[i].y) < 0.9:
			veins.append(Vector2(around[i].x * TAU * (mesh as CylinderMesh).bottom_radius, corners[i].y))
		else:
			veins.append(_laid_flat(corners[i], facing[i], length))
	arrays[Mesh.ARRAY_TEX_UV] = veins
	var veined := ArrayMesh.new()
	veined.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return veined


static func _laid_flat(corner: Vector3, facing: Vector3, length: int) -> Vector2:
	var looks: int = facing.abs().max_axis_index()
	if looks == length:
		return Vector2(corner[(length + 1) % 3], corner[(length + 2) % 3])
	return Vector2(corner[3 - length - looks], corner[length])


static func _along(from: Vector3, to: Vector3) -> Transform3D:
	var up: Vector3 = (to - from).normalized()
	var side: Vector3 = up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	return Transform3D(Basis(side, up, side.cross(up)), (from + to) * 0.5)
