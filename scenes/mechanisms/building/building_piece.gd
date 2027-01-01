class_name BuildingPiece
extends Node3D

const GOES_IN: float = 0.32
const HEMP_HANGS: float = 0.14
const SHINE: Color = Color(1.0, 0.95, 0.78, 0.3)

var kind: StringName
var part: MachinePart

var _turning: MeshInstance3D
var _trestle: MeshInstance3D
var _solid: StaticBody3D

static var _shine: StandardMaterial3D


static func of(what: StringName) -> BuildingPiece:
	var piece: BuildingPiece = BuildingPiece.new()
	piece.name = String(what).to_pascal_case()
	piece.kind = what
	return piece


static func standing_for(machine_part: MachinePart) -> BuildingPiece:
	var piece: BuildingPiece = BuildingPiece.of(machine_part.kind)
	piece.stand_as(machine_part)
	return piece


func _init() -> void:
	_turning = MeshInstance3D.new()
	add_child(_turning)


func _ready() -> void:
	_turning.mesh = PartShapes.turning(kind)


func _process(_delta: float) -> void:
	if part != null:
		_turning.rotation.x = part.angle


func stand_as(machine_part: MachinePart) -> void:
	part = machine_part
	transform = part.standing()
	_trestle = PartShapes.trestle(kind)
	add_child(_trestle)
	var body: CollisionShape3D = Solids.box(Vector3(part.half_length() * 2.0, MachinePart.AXLE_HEIGHT + 0.3, maxf(part.reach() * 1.6, 0.3)))
	body.position.y = (MachinePart.AXLE_HEIGHT + 0.3) * 0.5 - MachinePart.AXLE_HEIGHT
	_solid = Solids.furniture(self, [body])


func come_off() -> void:
	part = null
	_turning.rotation = Vector3.ZERO
	_trestle.queue_free()
	_solid.queue_free()


func lie_at(where: Vector3, turned: float) -> void:
	var is_long: bool = kind == MachinePart.SHAFT
	transform = Transform3D(Basis(Vector3.UP, turned) * (Basis.IDENTITY if is_long else Basis(Vector3.BACK, PI * 0.5)), where + Vector3.UP * 0.08)


func move_to(there: Transform3D) -> Tween:
	var from: Transform3D = transform
	var move: Tween = create_tween()
	move.tween_method(func(share: float) -> void: transform = from.interpolate_with(there, share), 0.0, 1.0, GOES_IN).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	return move


func shine(is_chosen: bool) -> void:
	if _shine == null:
		_shine = StandardMaterial3D.new()
		_shine.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_shine.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_shine.albedo_color = SHINE
	_turning.material_overlay = _shine if is_chosen else null


func gap_to(spot: Vector2) -> float:
	var middle: Vector2 = Vector2(global_position.x, global_position.z)
	if kind != MachinePart.SHAFT:
		return middle.distance_to(spot) - (part.reach() * 0.5 if part != null else 0.15)
	var half: Vector2 = Vector2(global_basis.x.x, global_basis.x.z).normalized()
	return Geometry2D.get_closest_point_to_segment(spot, middle - half, middle + half).distance_to(spot)
