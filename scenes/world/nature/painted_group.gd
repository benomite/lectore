class_name PaintedGroup
extends MultiMeshInstance3D

const CARD_SHADER: Shader = preload("res://shaders/painted_card.gdshader")
const SMALLEST: float = 0.82
const TALLEST: float = 1.15
const BLADES_PER_TUFT: int = 3

var spots: Array[Vector3] = []

var _stands: Array[Transform3D] = []
var _placed: Transform3D


static func grown(model: PackedScene, height: float, at: Array[Vector3], wind_reach: float, chance: RandomNumberGenerator) -> PaintedGroup:
	var plant: Dictionary = _single_mesh(model, height, wind_reach)
	return standing(plant["mesh"], at, _scattered(at, chance), plant["placed"])


static func leafy(species: Dictionary, height: float, at: Array[Vector3], wind_reach: float, chance: RandomNumberGenerator) -> PaintedGroup:
	var tree: ArrayMesh = LeafyTree.grown(species)
	for surface: int in tree.get_surface_count():
		_sway_in_the_wind(tree.surface_get_material(surface) as ShaderMaterial, wind_reach, 0.0, species["height"])
	return standing(tree, at, _scattered(at, chance), Transform3D(Basis.from_scale(Vector3.ONE * height / species["height"]), Vector3.ZERO))


static func built(model: PackedScene, height: float, at: Array[Vector3], turns: Array[float] = []) -> PaintedGroup:
	var piece: Dictionary = _single_mesh(model, height, 0.0)
	var upright: Array[Transform3D] = []
	for i: int in at.size():
		upright.append(Transform3D(Basis(Vector3.UP, turns[i] if i < turns.size() else 0.0), at[i]))
	return standing(piece["mesh"], at, upright, piece["placed"])


static func tufts(painting: Texture2D, height: float, at: Array[Vector3], wind_reach: float, chance: RandomNumberGenerator) -> PaintedGroup:
	return standing(_tuft(painting, height, wind_reach), at, _scattered(at, chance), Transform3D.IDENTITY)


static func card(painting: Texture2D, height: float, wind_reach: float = 0.0) -> QuadMesh:
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(height * painting.get_width() / painting.get_height(), height)
	quad.center_offset = Vector3(0.0, height * 0.5, 0.0)
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = CARD_SHADER
	material.set_shader_parameter(&"painting", painting)
	material.set_shader_parameter(&"wind_reach", wind_reach)
	quad.material = material
	return quad


func stop_the_postman(shape: CollisionShape3D) -> StaticBody3D:
	return Solids.furniture(self, _one_for_each(shape))


func hide_what_is_behind(radius: float, from: float, to: float) -> StaticBody3D:
	var crowns: Array[CollisionShape3D] = []
	for stand: Transform3D in _stands:
		var grown_by: float = stand.basis.get_scale().x
		var crown: CollisionShape3D = Solids.crown(radius * grown_by, from * grown_by, to * grown_by)
		crown.position += stand.origin
		crowns.append(crown)
	return Solids.foliage(self, crowns)


func _one_for_each(shape: CollisionShape3D) -> Array[CollisionShape3D]:
	var shapes: Array[CollisionShape3D] = []
	for stand: Transform3D in _stands:
		var placed: CollisionShape3D = shape.duplicate() as CollisionShape3D
		placed.transform = Transform3D(stand.basis.orthonormalized(), stand.origin) * shape.transform
		shapes.append(placed)
	shape.free()
	return shapes


func lean(index: int, angle: float) -> void:
	multimesh.set_instance_transform(index, _stands[index] * Transform3D(Basis(Vector3.BACK, angle), Vector3.ZERO) * _placed)


func grow_to(index: int, share: float) -> void:
	multimesh.set_instance_transform(index, _stands[index] * Transform3D(Basis.from_scale(Vector3.ONE * maxf(share, 0.001)), Vector3.ZERO) * _placed)


static func _tuft(painting: Texture2D, height: float, wind_reach: float) -> ArrayMesh:
	var blade: QuadMesh = card(painting, height, wind_reach)
	var surface: SurfaceTool = SurfaceTool.new()
	for i: int in BLADES_PER_TUFT:
		surface.append_from(blade, 0, Transform3D(Basis(Vector3.UP, PI * i / BLADES_PER_TUFT), Vector3.ZERO))
	surface.set_material(blade.material)
	return surface.commit()


static func _single_mesh(model: PackedScene, height: float, wind_reach: float) -> Dictionary:
	var standing: Node3D = PaintedModel.standing(model, height)
	var painted: MeshInstance3D = KitModel.meshes(standing)[0]
	var mesh: Mesh = painted.mesh.duplicate() as Mesh
	var bounds: AABB = mesh.get_aabb()
	var material: ShaderMaterial = painted.get_active_material(0).duplicate() as ShaderMaterial
	_sway_in_the_wind(material, wind_reach, bounds.position.y, bounds.size.y)
	mesh.surface_set_material(0, material)
	var placed: Transform3D = standing.transform * painted.transform if painted != standing else standing.transform
	standing.free()
	return {"mesh": mesh, "placed": placed}


static func _sway_in_the_wind(material: ShaderMaterial, wind_reach: float, foot: float, tall: float) -> void:
	material.set_shader_parameter(&"strength", wind_reach)
	material.set_shader_parameter(&"anchor_y", foot)
	material.set_shader_parameter(&"reach", tall)


static func _scattered(at: Array[Vector3], chance: RandomNumberGenerator) -> Array[Transform3D]:
	var transforms: Array[Transform3D] = []
	for spot: Vector3 in at:
		var turned: Basis = Basis(Vector3.UP, chance.randf() * TAU)
		transforms.append(Transform3D(turned.scaled(Vector3.ONE * chance.randf_range(SMALLEST, TALLEST)), spot))
	return transforms


static func standing(mesh: Mesh, at: Array[Vector3], transforms: Array[Transform3D], placed: Transform3D) -> PaintedGroup:
	var group: PaintedGroup = PaintedGroup.new()
	group.spots = at
	group._stands = transforms
	group._placed = placed
	group.multimesh = MultiMesh.new()
	group.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	group.multimesh.mesh = mesh
	group.multimesh.instance_count = transforms.size()
	for i: int in transforms.size():
		group.multimesh.set_instance_transform(i, transforms[i] * placed)
	return group
