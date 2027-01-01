class_name PulledSwing
extends Node3D

const RING_HEIGHT: float = 1.3
const HEAVY: float = 0.15
const PULLS_FROM: float = 0.5

var point: PullPoint

var _swing: TreeSwing = TreeSwing.new()
var _was_pulled: bool = false


static func at(where: Vector2) -> PulledSwing:
	var swing: PulledSwing = PulledSwing.new()
	swing.name = "PulledSwing"
	swing.position = YardPlan.on_ground(where)
	swing.point = PullPoint.at(where + Vector2(0.27, 0.0), RING_HEIGHT, HEAVY)
	return swing


func _ready() -> void:
	add_child(_swing)


func _process(_delta: float) -> void:
	var is_pulled: bool = point.pulled > PULLS_FROM
	if is_pulled and not _was_pulled:
		push()
	_was_pulled = is_pulled


func push() -> void:
	_swing.push()


func angle() -> float:
	return _swing.angle
