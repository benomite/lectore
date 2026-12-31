class_name FieldGate
extends Node3D

const HEIGHT: float = 1.15
const SWINGS_BY: float = -1.75
const OPENS_IN: float = 2.2
const PILLAR: float = 0.62
const STOPS_ABOVE: float = 1.8

var _leaf: Node3D = Node3D.new()
var _solid: StaticBody3D


static func between(from: Vector3, to: Vector3) -> FieldGate:
	var gate: FieldGate = FieldGate.new()
	gate.name = "FieldGate"
	gate.position = from
	gate.rotation.y = -Vector2(to.x - from.x, to.z - from.z).angle()
	gate._build(Vector2(from.x, from.z).distance_to(Vector2(to.x, to.z)), to.y - from.y)
	return gate


func open() -> void:
	_solid.collision_layer = 0
	create_tween().tween_property(_leaf, "rotation:y", SWINGS_BY, OPENS_IN).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func is_open() -> bool:
	return _solid.collision_layer == 0


func rattle() -> void:
	var push: Tween = create_tween()
	for angle: float in [-0.05, 0.02, -0.02, 0.0]:
		push.tween_property(_leaf, "rotation:y", angle, 0.12).set_trans(Tween.TRANS_SINE)


func _build(width: float, rise: float) -> void:
	var stone: Joinery = Joinery.of(Joinery.STONE, DryStoneWall.FACE, 1.3)
	for end: Vector2 in [Vector2(0.0, 0.0), Vector2(width, rise)]:
		stone.board(Vector3(PILLAR, 2.1, PILLAR), Vector3(end.x, end.y + 0.45, 0.0))
		stone.board(Vector3(PILLAR + 0.16, 0.14, PILLAR + 0.16), Vector3(end.x, end.y + 1.56, 0.0))
	add_child(stone.built("Pillars"))
	_leaf.position = Vector3(PILLAR * 0.5, 0.0, 0.0)
	_leaf.add_child(_bars(width - PILLAR).built("Bars"))
	add_child(_leaf)
	var barrier: CollisionShape3D = Solids.box(Vector3(width, STOPS_ABOVE + 0.5, 0.2))
	barrier.position = Vector3(width * 0.5, (STOPS_ABOVE - 0.5) * 0.5, 0.0)
	_solid = Solids.furniture(self, [barrier])
	var pillars: Array[CollisionShape3D] = []
	for along: float in [0.0, width]:
		var pillar: CollisionShape3D = Solids.box(Vector3(PILLAR, STOPS_ABOVE + 0.5, PILLAR))
		pillar.position = Vector3(along, (STOPS_ABOVE - 0.5) * 0.5, 0.0)
		pillars.append(pillar)
	Solids.furniture(self, pillars)


func _bars(length: float) -> Joinery:
	var wood: Joinery = Joinery.of(Joinery.WOOD, Joinery.PALE_WOOD)
	for height: float in [0.22, 0.46, 0.7, 1.02]:
		wood.board(Vector3(length - 0.1, 0.1, 0.05), Vector3(length * 0.5, height, 0.0))
	for along: float in [0.08, length * 0.5, length - 0.12]:
		wood.board(Vector3(0.11, HEIGHT - 0.1, 0.07), Vector3(along, 0.62, 0.0))
	return wood.beam(Vector3(0.1, 0.2, 0.045), Vector3(length - 0.15, 1.02, 0.045), 0.08)
