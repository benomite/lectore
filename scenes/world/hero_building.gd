class_name HeroBuilding
extends Building

@export var model: PackedScene
@export var height: float = 4.0
@export var yaw_degrees: float = 0.0
@export var model_facade_z: float = 0.5
@export var model_door_x: float = 0.0

const FACADE_PROBE_REACH: float = 4.0
const FACADE_LOOKS: Vector2i = Vector2i(6, 3)

var _model: Node3D


func _ready() -> void:
	_build()


func model_node() -> Node3D:
	return _model


func _paint() -> void:
	pass


func _paint_volume() -> void:
	pass


func _build() -> void:
	_model = model.instantiate() as Node3D
	_model.name = "Model"
	var turn: Transform3D = Transform3D(Basis(Vector3.UP, deg_to_rad(yaw_degrees)), Vector3.ZERO)
	var bounds: AABB = turn * HeroBuilding.mesh_bounds(_model)
	var model_scale: float = height / bounds.size.y
	var center_x: float = bounds.get_center().x
	_model.transform = Transform3D(turn.basis.scaled(Vector3.ONE * model_scale), Vector3(-center_x, -bounds.position.y, -model_facade_z) * model_scale)
	HeroBuilding.paint_with_its_own_painting(_model)
	add_child(_model)
	var front_props_depth: float = (bounds.end.z - model_facade_z) * model_scale
	door().position = Vector3((model_door_x - center_x) * model_scale, 0.0, maxf(DOOR_STANDOFF, front_props_depth))
	var depth: float = (model_facade_z - bounds.position.z) * model_scale
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(bounds.size.x * model_scale, height, depth)
	var shape_node: CollisionShape3D = get_node("Shape") as CollisionShape3D
	shape_node.shape = box
	shape_node.position = Vector3(0.0, height * 0.5, -depth * 0.5)


func facade_z_at(local_x: float, height: float) -> float:
	var front: float = -INF
	for mesh: MeshInstance3D in KitModel.meshes(_model):
		var to_building: Transform3D = HeroBuilding._transform_under(self, mesh)
		var to_mesh: Transform3D = to_building.affine_inverse()
		var hit: Dictionary = mesh.mesh.generate_triangle_mesh().intersect_segment(
			to_mesh * Vector3(local_x, height, FACADE_PROBE_REACH), to_mesh * Vector3(local_x, height, -FACADE_PROBE_REACH))
		if not hit.is_empty():
			front = maxf(front, (to_building * (hit["position"] as Vector3)).z)
	return 0.0 if is_inf(front) else front


func front_of(opening: Rect2) -> float:
	var front: float = -INF
	for across: int in FACADE_LOOKS.x + 1:
		for up: int in FACADE_LOOKS.y + 1:
			var spot: Vector2 = opening.position + opening.size * Vector2(float(across) / FACADE_LOOKS.x, float(up) / FACADE_LOOKS.y)
			front = maxf(front, facade_z_at(spot.x, spot.y))
	return front


static func mesh_bounds(root: Node3D) -> AABB:
	var bounds: AABB = AABB()
	var meshes: Array[MeshInstance3D] = KitModel.meshes(root)
	for i: int in meshes.size():
		var placed: AABB = HeroBuilding._transform_under(root, meshes[i]) * meshes[i].mesh.get_aabb()
		bounds = placed if i == 0 else bounds.merge(placed)
	return bounds


static func _transform_under(root: Node3D, node: Node3D) -> Transform3D:
	var placement: Transform3D = Transform3D.IDENTITY
	var current: Node = node
	while current != root:
		placement = (current as Node3D).transform * placement
		current = current.get_parent()
	return placement


static func paint_with_its_own_painting(root: Node3D) -> void:
	for mesh_node: MeshInstance3D in KitModel.meshes(root):
		for surface: int in mesh_node.mesh.get_surface_count():
			var original: BaseMaterial3D = mesh_node.mesh.surface_get_material(surface) as BaseMaterial3D
			if original != null:
				mesh_node.mesh.surface_set_material(surface, KitPainter.painted_in_uv(original.albedo_texture))
		mesh_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
