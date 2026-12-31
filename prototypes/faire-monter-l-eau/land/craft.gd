class_name Craft
extends RefCounted
## Les volumes simples de l'essai : boites, tubes, boules, une couleur chacun.

const WOOD: Color = Color("b98a5c")
const DARK_WOOD: Color = Color("86603f")
const ROPE: Color = Color("6a5238")
const WATER: Color = Color("6fa0c8")
const STONE: Color = Color("b8b0a2")
const METAL: Color = Color("8d9296")
const INK: Color = Color("4a3b32")

static var _paints: Dictionary = {}


static func paint(color: Color) -> StandardMaterial3D:
	if not _paints.has(color):
		var material: StandardMaterial3D = StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = 1.0
		material.metallic_specular = 0.1
		if color.a < 1.0:
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_paints[color] = material
	return _paints[color]


static func box(holder: Node3D, size: Vector3, at: Vector3, color: Color) -> MeshInstance3D:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	return _add(holder, mesh, Transform3D(Basis.IDENTITY, at), color)


static func ball(holder: Node3D, radius: float, at: Vector3, color: Color, squash: float = 1.0) -> MeshInstance3D:
	var mesh: SphereMesh = SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 14
	mesh.rings = 8
	return _add(holder, mesh, Transform3D(Basis.from_scale(Vector3(1.0, squash, 1.0)), at), color)


static func tube(holder: Node3D, from: Vector3, to: Vector3, radius: float, color: Color, end_radius: float = -1.0) -> MeshInstance3D:
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.bottom_radius = radius
	mesh.top_radius = radius if end_radius < 0.0 else end_radius
	mesh.height = maxf(0.01, from.distance_to(to))
	mesh.radial_segments = 10
	mesh.rings = 0
	return _add(holder, mesh, between(from, to), color)


static func between(from: Vector3, to: Vector3) -> Transform3D:
	var way: Vector3 = from.direction_to(to)
	var turn: Basis = Basis.IDENTITY if way.is_zero_approx() or way.is_equal_approx(Vector3.UP) else Basis(Vector3.RIGHT, PI) if way.is_equal_approx(Vector3.DOWN) else Basis(Quaternion(Vector3.UP, way))
	return Transform3D(turn, (from + to) * 0.5)


static func _add(holder: Node3D, mesh: Mesh, at: Transform3D, color: Color) -> MeshInstance3D:
	var part: MeshInstance3D = MeshInstance3D.new()
	part.mesh = mesh
	part.transform = at
	part.material_override = paint(color)
	holder.add_child(part)
	return part
