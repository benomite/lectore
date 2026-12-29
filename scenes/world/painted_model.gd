class_name PaintedModel
extends Node3D

@export var model: PackedScene
@export var height: float = 1.0
@export var solid_radius: float = 0.0

var figure: Node3D


static func of(scene: PackedScene, tall: float) -> PaintedModel:
	var painted: PaintedModel = PaintedModel.new()
	painted.model = scene
	painted.height = tall
	return painted


static func standing(scene: PackedScene, tall: float) -> Node3D:
	var placed: Node3D = scene.instantiate() as Node3D
	placed.name = "Model"
	var bounds: AABB = HeroBuilding.mesh_bounds(placed)
	var enlarged: float = tall / bounds.size.y
	var foot: Vector3 = Vector3(bounds.get_center().x, bounds.position.y, bounds.get_center().z)
	placed.transform = Transform3D(Basis.from_scale(Vector3.ONE * enlarged), -foot * enlarged)
	HeroBuilding.paint_with_its_own_painting(placed)
	return placed


func _ready() -> void:
	figure = PaintedModel.standing(model, height)
	add_child(figure)
	if solid_radius > 0.0:
		Solids.furniture(self, [Solids.post(solid_radius)])
