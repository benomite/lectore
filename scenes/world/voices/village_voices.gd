class_name VillageVoices
extends Node

const OVER_A_VILLAGER: float = 2.0
const OVER_THE_BIRD: float = 0.55
const ABOVE_THE_SPEAKER: float = 14.0

var bird: GuideBird
var bubble: WordLabel

var _speaker: Node3D
var _saying: Node3D


func _ready() -> void:
	if _speech() != null:
		_speech().connect(&"voiced", _on_voiced)


func _exit_tree() -> void:
	fall_silent()


func belong_to(id: String, body: Node3D) -> void:
	_speaker = body
	if _speech() != null:
		_speech().set(&"villager", id)


func belong_to_the_bird() -> void:
	belong_to("", bird)


func fall_silent() -> void:
	belong_to("", null)


func speaker() -> Node3D:
	return _speaker if is_instance_valid(_speaker) else null


func is_the_bird_reading() -> bool:
	return _saying == bird and _is_heard()


func _process(delta: float) -> void:
	var talking: Node3D = _saying if is_instance_valid(_saying) and _is_heard() else null
	bird.talking = talking == bird
	if talking is PaintedCharacter:
		(talking as PaintedCharacter).talk(delta)
	if talking != null:
		_speech().call(&"heard_from", _on_screen(talking))
	if bubble.visible and speaker() != null:
		_hang_the_bubble_over(speaker())


func _on_voiced(who: String) -> void:
	_saying = bird if who == "" or speaker() == null else speaker()


func _hang_the_bubble_over(body: Node3D) -> void:
	bubble.size = Vector2.ZERO
	var paper: Vector2 = bubble.get_combined_minimum_size()
	var head: Vector2 = _on_screen(body)
	var room: Vector2 = bubble.get_viewport_rect().size - paper - Vector2.ONE * WordLabel.SCREEN_MARGIN
	var wanted: Vector2 = Vector2(head.x - paper.x * 0.5, head.y - paper.y - ABOVE_THE_SPEAKER)
	bubble.position = wanted.clamp(Vector2.ONE * WordLabel.SCREEN_MARGIN, room.max(Vector2.ONE * WordLabel.SCREEN_MARGIN))


func _on_screen(body: Node3D) -> Vector2:
	var middle: Vector2 = bubble.get_viewport_rect().size * 0.5
	var camera: Camera3D = body.get_viewport().get_camera_3d()
	var head: Vector3 = body.global_position + Vector3.UP * (OVER_THE_BIRD if body == bird else OVER_A_VILLAGER)
	if camera == null or camera.is_position_behind(head):
		return middle
	return camera.unproject_position(head) / body.get_viewport().get_visible_rect().size * bubble.get_viewport_rect().size


func _is_heard() -> bool:
	return _speech() != null and bool(_speech().call(&"is_speaking"))


func _speech() -> Node:
	return get_node_or_null(^"/root/Speech")
