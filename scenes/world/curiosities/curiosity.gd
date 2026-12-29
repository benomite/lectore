class_name Curiosity
extends Node3D

const ARM_LENGTH: float = 1.5

var verb: StringName = &"touch"
var kind: StringName = &""
var reach: float = ARM_LENGTH
var sayings: Array[String] = []
var sound: StringName = &""
var bends_down: bool = false
var is_open: bool = true
var gives_way: bool = false

var _reaction: Callable = Callable()
var _answer: Callable = next_saying
var _said: int = -1


static func of(what: StringName, action: StringName, size: float = 0.0) -> Curiosity:
	var curiosity: Curiosity = Curiosity.new()
	curiosity.name = "Curiosity_%s" % what
	curiosity.kind = what
	curiosity.verb = action
	curiosity.reach = ARM_LENGTH + size
	return curiosity


func heard(noise: StringName) -> Curiosity:
	sound = noise
	return self


func after_the_others() -> Curiosity:
	gives_way = true
	return self


func low() -> Curiosity:
	bends_down = true
	return self


func reacting(reaction: Callable) -> Curiosity:
	_reaction = reaction
	return self


func saying(lines: Array) -> Curiosity:
	sayings.assign(lines)
	return self


func answering(answer: Callable) -> Curiosity:
	_answer = answer
	return self


func gap_to(ground: Vector3) -> float:
	var away: Vector3 = global_position - ground
	return Vector2(away.x, away.z).length() - reach


func is_at_hand(ground: Vector3) -> bool:
	return is_open and is_visible_in_tree() and gap_to(ground) <= 0.0


func touch(postman: Postman) -> String:
	postman.turn_to(global_position)
	if bends_down:
		postman.bend_down()
	var player: Node = get_node_or_null(^"/root/Sound")
	if player != null and sound != &"":
		player.call(&"play_sfx", sound)
	if _reaction.is_valid():
		_reaction.call(postman)
	return _answer.call()


func next_saying() -> String:
	if sayings.is_empty():
		return ""
	_said = (_said + 1) % sayings.size()
	return sayings[_said]
