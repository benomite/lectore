class_name Spade
extends Node3D

enum {PLANTED, IN_HANDS, ON_HIS_BACK}

const LONG: float = 1.3
const LOW_GRIP: float = 0.64
const HIGH_GRIP: float = 1.2
const CARRIED: Array[Vector3] = [Vector3(0.14, 0.44, 0.98), Vector3(-0.3, 0.88, -0.12)]
const SLUNG: Array[Vector3] = [Vector3(-0.3, 1.48, -0.2), Vector3(0.28, 0.33, -0.24)]
const AGAINST_HIM: Vector3 = Vector3(-0.12, 0.98, 0.2)
const BITES: float = 0.24
const TIPS_FROM: float = 0.32
const THRUSTS_IN: float = 0.3
const LIFTS_IN: float = 0.36
const TIPS_IN: float = 0.26
const CHANGES_HANDS_IN: float = 0.32
const SPINE: String = "mixamorig_Spine2"
const SOIL: Color = Color(0.72, 0.56, 0.38)

var place: int = PLANTED
var is_loaded: bool = false

var _postman: Postman
var _back: BoneAttachment3D
var _clod: Node3D


static func planted(postman: Postman, at: Vector3) -> Spade:
	var spade: Spade = Spade.new()
	spade.name = "Spade"
	spade._postman = postman
	spade.transform = Transform3D(Basis.from_euler(Vector3(0.16, 0.5, 0.1)), at + Vector3.DOWN * 0.12)
	return spade


func _ready() -> void:
	add_child(Joinery.of(Joinery.WOOD, Joinery.OAK).pole(Vector3.UP * 0.28, Vector3.UP * LONG, 0.022).pole(Vector3(-0.1, LONG, 0.0), Vector3(0.1, LONG, 0.0), 0.022).built("Handle"))
	add_child(Joinery.of(Joinery.PLASTER, Joinery.IRON).board(Vector3(0.24, 0.34, 0.02), Vector3(0.0, 0.17, 0.0)).built("Blade"))
	_clod = _lump_of_earth()
	_clod.position = Vector3(0.0, 0.17, 0.08)
	_clod.visible = false
	add_child(_clod)
	_back = BoneAttachment3D.new()
	_back.bone_name = SPINE
	_postman.character().skeleton().add_child(_back)


func grip(side: float) -> Vector3:
	return to_global(Vector3.UP * (LOW_GRIP if side > 0.0 else HIGH_GRIP))


func draw() -> void:
	reparent(_postman.character())
	place = IN_HANDS
	await _move_to(_held_from(CARRIED[0], CARRIED[1]), CHANGES_HANDS_IN)


func sling() -> void:
	await _move_to(_held_from(SLUNG[0], SLUNG[1]), CHANGES_HANDS_IN)
	reparent(_back)
	place = ON_HIS_BACK


func thrust_into(there: Vector3) -> void:
	var tip: Vector3 = _postman.character().to_local(there)
	await _move_to(_held_from(tip, AGAINST_HIM), THRUSTS_IN)
	await _move_to(_held_from(tip + Vector3.DOWN * BITES, AGAINST_HIM), THRUSTS_IN * 0.5)


func lift_the_earth() -> void:
	is_loaded = true
	_clod.visible = true
	await _move_to(_held_from(CARRIED[0], CARRIED[1]), LIFTS_IN)


func tip_out_over(there: Vector3) -> void:
	var tip: Vector3 = _postman.character().to_local(there) + Vector3.UP * TIPS_FROM
	var over: Transform3D = _held_from(tip, AGAINST_HIM)
	await _move_to(over, TIPS_IN)
	await _move_to(over * Transform3D(Basis(Vector3.UP, PI * 0.8), Vector3.ZERO), TIPS_IN)
	is_loaded = false
	_clod.visible = false


func carry_again() -> void:
	await _move_to(_held_from(CARRIED[0], CARRIED[1]), LIFTS_IN)


func _move_to(there: Transform3D, seconds: float) -> void:
	var from: Transform3D = transform
	var move: Tween = create_tween()
	move.tween_method(func(share: float) -> void: transform = from.interpolate_with(there, share), 0.0, 1.0, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await move.finished


static func _held_from(tip: Vector3, handle: Vector3) -> Transform3D:
	var up: Vector3 = tip.direction_to(handle)
	var side: Vector3 = Vector3.RIGHT.slide(up).normalized()
	return Transform3D(Basis(side, up, side.cross(up)), tip)


static func _lump_of_earth() -> Node3D:
	var soil: Joinery = Joinery.of(Joinery.PLASTER, SOIL)
	for lump: Vector4 in [Vector4(0.0, 0.0, 0.0, 0.15), Vector4(0.1, -0.06, 0.02, 0.1), Vector4(-0.1, -0.04, 0.0, 0.11), Vector4(0.03, 0.1, 0.02, 0.1), Vector4(-0.04, 0.05, 0.06, 0.09)]:
		var ball: SphereMesh = SphereMesh.new()
		ball.radius = lump.w
		ball.height = lump.w * 1.6
		ball.radial_segments = 9
		ball.rings = 5
		soil.piece(ball, Transform3D(Basis(Vector3.UP, lump.x * 20.0), Vector3(lump.x, lump.y, lump.z)))
	return soil.built("Clod")
