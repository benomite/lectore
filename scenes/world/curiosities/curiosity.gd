class_name Curiosity
extends Node3D

const ARM_LENGTH: float = 1.5

var kind: StringName = &""
var reach: float = ARM_LENGTH
var sound: StringName = &""
var bends_down: bool = false
var is_open: bool = true
var reach_up: float = INF
var gives_way: bool = false
var is_already_written: bool = false
var small_talk: SmallTalk = null

var _reaction: Callable = Callable()
var _answer: Callable = Callable()


static func of(what: StringName, size: float = 0.0) -> Curiosity:
	var curiosity: Curiosity = Curiosity.new()
	curiosity.name = "Curiosity_%s" % what
	curiosity.kind = what
	curiosity.reach = ARM_LENGTH + size
	return curiosity


static func sign_to_read(what: StringName, size: float, reading: Callable) -> Curiosity:
	var board: Curiosity = Curiosity.of(what, size).answering(reading)
	board.is_already_written = true
	return board


static func nearest(among: Array[Curiosity], ground: Vector3) -> Curiosity:
	var closest: Curiosity = null
	for curiosity: Curiosity in among:
		if curiosity.is_at_hand(ground) and (closest == null or curiosity._comes_before(closest, ground)):
			closest = curiosity
	return closest


func _comes_before(other: Curiosity, ground: Vector3) -> bool:
	if gives_way != other.gives_way:
		return other.gives_way
	return gap_to(ground) < other.gap_to(ground)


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


func answering(answer: Callable) -> Curiosity:
	_answer = answer
	return self


func chatting(lines: Array) -> Curiosity:
	small_talk = SmallTalk.new(lines)
	return answering(small_talk.next_line)


func gap_to(ground: Vector3) -> float:
	var away: Vector3 = global_position - ground
	return Vector2(away.x, away.z).length() - reach


func is_at_hand(ground: Vector3) -> bool:
	return is_open and is_visible_in_tree() and gap_to(ground) <= 0.0 and absf(global_position.y - ground.y) <= reach_up


func touch(postman: Postman) -> String:
	postman.turn_to(global_position)
	if bends_down:
		postman.bend_down()
	var player: Node = get_node_or_null(^"/root/Sound")
	if player != null and sound != &"":
		player.call(&"play_sfx", sound)
	if _reaction.is_valid():
		_reaction.call(postman)
	return _answer.call() if _answer.is_valid() else ""
