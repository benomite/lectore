class_name Joinery
extends RefCounted

const WOOD: Texture2D = preload("res://assets/art/faces/wall_wood_v1.png")
const STONE: Texture2D = preload("res://assets/art/faces/wall_stone_v1.png")
const PLASTER: Texture2D = preload("res://assets/art/faces/wall_plaster_v1.png")
const SHINGLES: Texture2D = preload("res://assets/art/faces/roof_shingles_v1.png")
const OAK: Color = Color(0.86, 0.66, 0.5)
const DARK_OAK: Color = Color(0.62, 0.47, 0.38)
const PALE_WOOD: Color = Color(1.0, 0.84, 0.68)
const IRON: Color = Color(0.42, 0.42, 0.5)
const CREAM: Color = Color(1.0, 0.97, 0.9)

var _brush: SurfaceTool = SurfaceTool.new()
var _paint: ShaderMaterial


static func of(painting: Texture2D, tint: Color, tile: float = 1.4) -> Joinery:
	var work: Joinery = Joinery.new()
	work._paint = PaintedFace.material(PaintedFace.WALL, painting, tile)
	work._paint.set_shader_parameter(&"tint", tint)
	work._paint.set_shader_parameter(&"painted_on_the_model", true)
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
	_brush.append_from(mesh, 0, placed)
	return self


func built(piece_name: String) -> MeshInstance3D:
	_brush.set_material(_paint)
	var made: MeshInstance3D = MeshInstance3D.new()
	made.name = piece_name
	made.mesh = _brush.commit()
	return made


static func _along(from: Vector3, to: Vector3) -> Transform3D:
	var up: Vector3 = (to - from).normalized()
	var side: Vector3 = up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	return Transform3D(Basis(side, up, side.cross(up)), (from + to) * 0.5)
