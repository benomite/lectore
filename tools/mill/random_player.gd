extends Node

const LANDS_WITHIN: float = 15.0
const DEEPEST: float = -5.0
const WalkingMap: GDScript = preload("res://tools/mill/walking_map.gd")
const AREAS: Dictionary = {"outside": Rect2(-25, -21, 50, 40.5), "kitchen": Rect2(295, -5, 10, 10), "loft": Rect2(295, -5, 10, 10)}
const STAIR_FOOT: Vector2 = Vector2(MillStairs.FOOT - 0.4, -2.28)
const STAIR_TOP: Vector2 = Vector2(MillStairs.TOP + 0.25, -2.28)
const ERRANDS: Dictionary = {
	"go_word_1": [&"word_1"], "go_word_2": [&"word_2"], "go_word_3": [&"word_3"], "go_crank": [&"crank"], "go_small_gate": [&"small_gate"], "go_crank_left": [&"small_gate", &"big_gate"], "water_missing": [&"small_gate", &"big_gate"], "wheel_held": [&"brake_lever"], "go_wheel": [&"big_gate", &"small_gate"], "go_gear": [&"gear", &"well"], "go_word_4": [&"word_4"],
	"go_word_5": [&"boat"], "go_word_6": [&"word_6"], "go_loft_notebook": [&"loft_notebook"], "go_basket": [&"loft_basket"],
}
const PRESSED_AT_RANDOM: Array[StringName] = [&"interact", &"interact", &"interact", &"interact", &"interact", &"interact", &"interact", &"interact", &"map", &"map", &"cancel", &"read_aloud", &"bell", &"move_left", &"move_right"]
const WALKS: Array[StringName] = [&"move_left", &"move_right", &"move_forward", &"move_back"]
const STUCK_AFTER: float = 9.0
const LOCKED_AFTER: float = 6.0
const PUSHED_OUT_AFTER: float = 0.3
const BODY: float = 0.2
const FARTHEST_EYE: float = 16.0

var chance: RandomNumberGenerator = RandomNumberGenerator.new()
var game: Main
var clock: float = 0.0
var seconds_to_play: float = 600.0
var recent: PackedStringArray = []
var complaints: Dictionary = {}
var touched: Dictionary = {}
var nearby: Dictionary = {}

var _in_the_air_for: Dictionary = {}
var _maps: Dictionary = {}
var _way: PackedVector2Array = []
var _goal: Vector3 = Vector3.INF
var _heading: Vector3 = Vector3.ZERO
var _next_whim: float = 0.0
var _next_press: float = 0.0
var _last_spot: Vector3 = Vector3.INF
var _still_for: float = 0.0
var _locked_for: float = 0.0
var _inside_for: float = 0.0
var _visits: int = 0
var _finished: int = 0


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	process_physics_priority = 100
	var asked: PackedStringArray = OS.get_cmdline_user_args()
	chance.seed = int(asked[0])
	seconds_to_play = float(asked[1])
	game = (load("res://scenes/main/main.tscn") as PackedScene).instantiate() as Main
	game.quitter = func() -> void: _complain("the game asked to quit")
	game.process_mode = PROCESS_MODE_PAUSABLE
	add_child(game)


func _physics_process(delta: float) -> void:
	clock += delta
	if game.mill_scene == null:
		_visits += 1
		game.go_to_the_mill()
		_say("enters the mill")
		_goal = Vector3.INF
		_last_spot = Vector3.INF
		_still_for = 0.0
	elif game.pause_card != null:
		_leave_the_pause()
	else:
		_play(delta)
	if clock > seconds_to_play:
		_report()
		get_tree().quit()


func _leave_the_pause() -> void:
	if chance.randf() < 0.02:
		_release_the_walk()
		if chance.randf() < 0.12:
			_say("back to the title")
			game.back_to_title()
		else:
			_say("resumes")
			game.close_pause()


func _play(delta: float) -> void:
	var mill: MillScene = game.mill_scene
	_next_whim -= delta
	_next_press -= delta
	if _next_whim <= 0.0:
		_have_a_whim(mill)
	_walk(mill)
	mill._camera.turn(Vector2(chance.randfn(0.0, 0.03), chance.randfn(0.0, 0.015)))
	if mill.bag.visible:
		_rummage(mill)
	if _next_press <= 0.0:
		_next_press = chance.randf_range(0.05, 1.6)
		_press(PRESSED_AT_RANDOM[chance.randi() % PRESSED_AT_RANDOM.size()], mill)
	if game.mill_scene == mill and game.pause_card == null:
		_look_for_trouble(mill, delta)


func _have_a_whim(mill: MillScene) -> void:
	_next_whim = chance.randf_range(1.0, 9.0)
	var near: Array[Curiosity] = mill.curiosities.all.filter(func(thing: Curiosity) -> bool: return thing.is_visible_in_tree() and thing.global_position.distance_to(mill.postman().global_position) < 60.0)
	if chance.randf() < 0.8 and not near.is_empty():
		var chosen: Curiosity = _errand(mill) if chance.randf() < 0.5 else _any_kind(near)
		_goal = chosen.global_position
		_way = _way_to(mill, _goal)
		_next_whim = _way.size() * WalkingMap.CELL / 2.0 + chance.randf_range(0.5, 4.0)
		_say("goes to %s" % chosen.kind)
	else:
		_goal = Vector3.INF
		_heading = Vector3.FORWARD.rotated(Vector3.UP, chance.randf() * TAU) if chance.randf() < 0.85 else Vector3.ZERO
		_say("wanders")


func _any_kind(near: Array[Curiosity]) -> Curiosity:
	var kinds: Dictionary = {}
	for thing: Curiosity in near:
		kinds[thing.kind] = thing
	return kinds.values()[chance.randi() % kinds.size()]


func _errand(mill: MillScene) -> Curiosity:
	var kinds: Array = [&"louise"]
	if mill.story.has(&"letter_given") and not mill.story.has(&"last_word"):
		kinds = ERRANDS[mill.story.the_way_on(mill.works)]
	if MillPlan.distance_to_island(Vector2(mill.postman().global_position.x, mill.postman().global_position.z)) < 0.6 and &"boat" in kinds:
		kinds = [&"word_5"]
	var wanted: Curiosity = mill.curiosities.of_kind(kinds[chance.randi() % kinds.size()])
	var is_inside: bool = _place_of(mill.postman().global_position) != "outside"
	if is_inside == (_place_of(wanted.global_position) != "outside"):
		return wanted
	return mill.curiosities.of_kind(&"front_door" if is_inside else &"door")


func _way_to(mill: MillScene, goal: Vector3) -> PackedVector2Array:
	var here: Vector3 = mill.postman().global_position
	if _place_of(here) == _place_of(goal):
		return _map_around(mill).way(here, goal)
	var room: Vector2 = Vector2(MillIndoors.KITCHEN_AT.x, MillIndoors.KITCHEN_AT.z)
	var ends: Array[Vector2] = [room + STAIR_FOOT, room + STAIR_TOP]
	if _place_of(here) == "loft":
		ends.reverse()
	var climb: PackedVector2Array = _map_around(mill).way(here, Vector3(ends[0].x, here.y, ends[0].y))
	var strides: int = ceili(ends[0].distance_to(ends[1]) / WalkingMap.CELL)
	for i: int in strides + 1:
		climb.append(ends[0].lerp(ends[1], float(i) / strides))
	return climb


func _place_of(spot: Vector3) -> String:
	return "outside" if spot.x < 200.0 else ("kitchen" if spot.y < MillStairs.RISE * 0.5 else "loft")


func _walk(mill: MillScene) -> void:
	var wanted: Vector3 = _heading
	if _goal != Vector3.INF:
		wanted = _next_step(mill.postman().global_position)
	if mill.bank.boat.is_boarded() and "word_5" not in mill.story.already_read:
		wanted = Vector3(MillPlan.island.x, 0.0, MillPlan.island.y) - mill.postman().global_position
	wanted = wanted.normalized()
	var view: Basis = mill._camera.global_basis
	var right: Vector3 = Vector3(view.x.x, 0.0, view.x.z).normalized()
	var back: Vector3 = Vector3(view.z.x, 0.0, view.z.z).normalized()
	_tilt(&"move_left", &"move_right", wanted.dot(right))
	_tilt(&"move_forward", &"move_back", wanted.dot(back))


func _map_around(mill: MillScene) -> RefCounted:
	var place: String = _place_of(mill.postman().global_position)
	if not _maps.has(place):
		_maps[place] = WalkingMap.new(AREAS[place], mill)
	return _maps[place]


func _next_step(here: Vector3) -> Vector3:
	while not _way.is_empty() and _way[0].distance_to(Vector2(here.x, here.z)) < 0.35:
		_way.remove_at(0)
	return Vector3.ZERO if _way.is_empty() else Vector3(_way[0].x - here.x, 0.0, _way[0].y - here.z)


func _tilt(negative: StringName, positive: StringName, amount: float) -> void:
	for side: Array in [[negative, -amount], [positive, amount]]:
		if side[1] > 0.05:
			Input.action_press(side[0], side[1])
		else:
			Input.action_release(side[0])


func _rummage(mill: MillScene) -> void:
	var things: Array[StringName] = mill.story.in_the_bag(mill.works)
	if chance.randf() < 0.05 and not things.is_empty():
		var thing: StringName = things[chance.randi() % things.size()]
		_say("takes %s out of the bag" % thing)
		mill.bag.choose(thing)


func _release_the_walk() -> void:
	for way: StringName in WALKS:
		Input.action_release(way)


func _press(action: StringName, mill: MillScene) -> void:
	var near: Curiosity = mill.curiosities.at_hand(mill.postman().global_position)
	if action == &"interact" and mill.is_free() and near != null:
		touched[near.kind] = touched.get(near.kind, 0) + 1
		_say("touches %s" % near.kind)
		if near.global_position == _goal and chance.randf() < 0.7:
			_next_whim = 0.0
	else:
		_say("presses %s" % action)
	for pressed: bool in [true, false]:
		var event: InputEventAction = InputEventAction.new()
		event.action = action
		event.pressed = pressed
		Input.parse_input_event(event)
	Input.flush_buffered_events()


func _look_for_trouble(mill: MillScene, delta: float) -> void:
	var walker: Postman = mill.postman()
	var here: Vector3 = walker.global_position
	var spot: Vector2 = Vector2(here.x, here.z)
	var inside: bool = MillIndoors.is_indoors(spot)
	var is_carried: bool = mill.bank.boat.is_boarded() or mill.bank.swing.rider != null or walker.seated
	for thing: Curiosity in mill.curiosities.all:
		if thing.is_at_hand(here):
			nearby[thing.kind] = true
	if not here.is_finite():
		_complain("the postman is nowhere")
	if not inside and not MillPlan.is_in_the_meadow(spot) and not mill._is_crossing:
		_complain("out of the map", here)
	if walker.controlled and not is_carried and not walker.swimming and not mill._is_crossing:
		var ground: float = walker.walk_height.call(spot)
		if absf(here.y - ground) > 0.12:
			_complain("feet %.1f m from the ground" % (here.y - ground), here)
		_inside_for = _inside_for + delta if _is_inside_something(mill, here) else 0.0
		if _inside_for > PUSHED_OUT_AFTER:
			_complain("body inside a solid", here)
	if walker.controlled == false and not is_carried and mill.is_free():
		_locked_for += delta
		if _locked_for > LOCKED_AFTER:
			_complain("nobody holds the postman and he does not answer", here)
	else:
		_locked_for = 0.0
	if walker.controlled and is_carried and (mill.bank.boat.is_boarded() or mill.bank.swing.rider != null):
		_complain("walks while carried", here)
	if mill.bank.boat.is_boarded() and not mill.bank.boat.is_stepping and here.distance_to(mill.bank.boat.global_position) > 1.5:
		_complain("the boat lost its rower", here)
	_look_for_a_trap(mill, walker, here, delta, is_carried)
	_look_at_the_camera(mill, here, inside)
	_look_for_lost_things(mill, delta)
	if mill.story.has(&"reply") and not mill.has_meta(&"counted"):
		mill.set_meta(&"counted", true)
		_finished += 1
		print("FINISHED at %.0f s" % clock)


func _look_for_lost_things(mill: MillScene, delta: float) -> void:
	for thing: LooseThing in mill.loose.all:
		_in_the_air_for[thing] = _in_the_air_for.get(thing, 0.0) + delta if thing.state == LooseThing.State.FLYING else 0.0
		if _in_the_air_for[thing] > LANDS_WITHIN:
			_in_the_air_for[thing] = 0.0
			_complain("%s never lands" % thing.kind, thing.global_position)
		if not thing.global_position.is_finite() or thing.global_position.y < DEEPEST:
			_complain("%s fell out of the world" % thing.kind, thing.global_position)


func _look_for_a_trap(mill: MillScene, walker: Postman, here: Vector3, delta: float, is_carried: bool) -> void:
	var wants_to_walk: bool = Postman.input_vector().length() > 0.3 and walker.controlled and mill.is_free() and not is_carried
	if not wants_to_walk:
		return
	if _last_spot == Vector3.INF or here.distance_to(_last_spot) > 0.5:
		_last_spot = here
		_still_for = 0.0
		return
	_still_for += delta
	if _still_for > STUCK_AFTER and _is_walled_in(walker):
		_complain("trapped", here)


func _is_walled_in(walker: Postman) -> bool:
	for i: int in 16:
		var step: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 16) * 0.6
		if not walker.test_move(walker.global_transform.translated(Vector3.UP * 0.05), step):
			return false
	return true


func _look_at_the_camera(mill: MillScene, here: Vector3, inside: bool) -> void:
	var eye: Vector3 = mill._camera.global_position
	if not eye.is_finite():
		_complain("the camera is nowhere", here)
		return
	if not inside and not mill._is_crossing and eye.y < MillRelief.height_at(Vector2(eye.x, eye.z)) + 0.1:
		_complain("the camera is under the ground", here)
	if not inside and not mill._is_crossing and eye.y < mill.works.pond_level and MillPlan.distance_to_pond(Vector2(eye.x, eye.z)) < -0.3:
		_complain("the camera is under the pond", here)
	if not mill._is_crossing and eye.distance_to(here) > FARTHEST_EYE:
		_complain("the camera left the postman", here)


func _is_inside_something(mill: MillScene, here: Vector3) -> bool:
	var body: CapsuleShape3D = CapsuleShape3D.new()
	body.radius = BODY
	body.height = 1.1
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = body
	query.transform.origin = here + Vector3.UP * 0.8
	query.collision_mask = Solids.WALLS | Solids.FURNITURE
	query.exclude = [mill.postman().get_rid()]
	return not mill.postman().get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func _say(what: String) -> void:
	recent.append(what)
	if recent.size() > 8:
		recent.remove_at(0)


func _complain(what: String, where: Vector3 = Vector3.ZERO) -> void:
	var place: String = "%s near (%d, %d)" % [what, roundi(where.x), roundi(where.z)]
	if complaints.has(place):
		complaints[place] += 1
		return
	complaints[place] = 1
	print("TROUBLE t=%.0f %s at %s after %s" % [clock, what, where.snappedf(0.1), ", ".join(recent)])


func _report() -> void:
	print("PLAYED %.0f s, %d visits, %d stories finished, %d nodes, %d orphans" % [clock, _visits, _finished, Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)])
	print("STORY ", game.mill_scene.story.to_dict())
	print("NEVER AT HAND ", game.mill_scene.curiosities.all.map(func(thing: Curiosity) -> StringName: return thing.kind).filter(func(kind: StringName) -> bool: return not nearby.has(kind)))
	print("TOUCHED ", touched)
	var never: Array = nearby.keys().filter(func(kind: StringName) -> bool: return not touched.has(kind))
	print("AT HAND BUT NEVER TOUCHED ", never)
	for place: String in complaints:
		print("COUNT %d %s" % [complaints[place], place])
