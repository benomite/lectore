class_name RopeHook
extends Node3D

const FULL_PULL: float = 0.84
const PULLED_BY_HAND_IN: float = 0.45

var stands_at: Vector2
var runs_over: Vector3
var ring: Callable
var pull: Callable
var is_roped: bool = false


static func on(thing: Node3D, where_he_stands: Vector2, over: Vector3, ring_of: Callable, pulled: Callable) -> RopeHook:
	var hook: RopeHook = RopeHook.new()
	hook.name = "RopeHook"
	hook.stands_at = where_he_stands
	hook.runs_over = over
	hook.ring = ring_of
	hook.pull = pulled
	thing.add_child(hook)
	return hook


func pull_by_hand() -> void:
	var tug: Tween = create_tween()
	tug.tween_method(pull, 0.0, FULL_PULL, PULLED_BY_HAND_IN).set_trans(Tween.TRANS_SINE)
	tug.tween_method(pull, FULL_PULL, 0.0, PULLED_BY_HAND_IN).set_trans(Tween.TRANS_SINE)


func offer_to_be_pulled(hand: BrookHand, ahead: Vector2) -> Array[AtHand]:
	if not hand.is_free() or is_roped:
		return []
	return [AtHand.of(get_parent() as Node3D, stands_at.distance_to(ahead) * BrookHand.EASY_TO_FIND, hand.reach_out_to.bind((get_parent() as Node3D).global_position, pull_by_hand))]
