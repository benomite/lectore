class_name WaterFence
extends Node3D

const POST_EVERY: float = 2.1
const PALE_EVERY: float = 0.36
const ABOVE_THE_WATER: float = 0.85
const UNDER_THE_WATER: float = 1.4
const STOPS_ABOVE: float = 2.6
const WEATHERED: Color = Color(0.74, 0.62, 0.54)


static func across(from: Vector2, to: Vector2, water: float) -> WaterFence:
	var fence: WaterFence = WaterFence.new()
	fence.name = "WaterFence"
	fence.position = Vector3(from.x, water, from.y)
	fence.rotation.y = -(to - from).angle()
	fence._build(from.distance_to(to))
	return fence


func _build(length: float) -> void:
	var wood: Joinery = Joinery.of(Joinery.WOOD, WEATHERED)
	var posts: int = ceili(length / POST_EVERY)
	for i: int in posts + 1:
		var along: float = length * i / posts
		wood.pole(Vector3(along, -UNDER_THE_WATER, 0.0), Vector3(along, ABOVE_THE_WATER + 0.16, 0.0), 0.085, 0.07)
	for height: float in [0.22, 0.7]:
		wood.board(Vector3(length + 0.3, 0.11, 0.07), Vector3(length * 0.5, height, 0.08))
	var pales: int = roundi(length / PALE_EVERY)
	for i: int in pales:
		var along: float = (i + 0.5) * length / pales
		wood.board(Vector3(0.1, 1.25 + sin(i * 5.3) * 0.08, 0.035), Vector3(along, 0.2, 0.14), Vector3(0.0, 0.0, sin(i * 3.7) * 0.04))
	add_child(wood.built("Pales"))
	var solid: CollisionShape3D = Solids.box(Vector3(length + 0.3, UNDER_THE_WATER + STOPS_ABOVE, 0.3))
	solid.position = Vector3(length * 0.5, (STOPS_ABOVE - UNDER_THE_WATER) * 0.5, 0.0)
	Solids.furniture(self, [solid])
