class_name LooseThings
extends Node3D

signal splashed(thing: LooseThing)
signal skipped(thing: LooseThing)
signal knocked(thing: LooseThing, force: float)
signal landed(thing: LooseThing, force: float)
signal hit_something(thing: LooseThing)

const APPLES_FALL_BY: int = 2
const APPLES_ON_A_TREE: int = 6
const CROWN_REACH: Vector2 = Vector2(0.6, 1.25)
const FALLS_FROM: float = 1.9
const NOBODY_LOOKS_FROM: float = 16.0
const TARGET_FORGETS_IN: float = 1.2

var place: LoosePlace
var all: Array[LooseThing] = []

var _targets: Array[Dictionary] = []
var _apples_left: Dictionary = {}
var _washed_away: Array[LooseThing] = []
var _postman: Node3D


func _init(where: LoosePlace, postman: Node3D) -> void:
	place = where
	_postman = postman


func _ready() -> void:
	var lying: Dictionary = MillPlan.map["loose"]
	for kind: String in lying:
		for spot: Vector2 in VillagePlan.points(lying[kind]):
			_add(StringName(kind)).lie_at(spot)


func _physics_process(delta: float) -> void:
	for target: Dictionary in _targets:
		target["rests"] = maxf(0.0, float(target["rests"]) - delta)
	for thing: LooseThing in all:
		if thing.state == LooseThing.State.FLYING:
			_hit_what_it_meets(thing)
	_bring_back_what_the_river_took()


func nearest(feet: Vector3, arm: float) -> LooseThing:
	var closest: LooseThing = null
	for thing: LooseThing in all:
		if thing.is_at_hand(feet, arm) and (closest == null or feet.distance_squared_to(thing.position) < feet.distance_squared_to(closest.position)):
			closest = thing
	return closest


func lying_near(spot: Vector3, within: float, kind: StringName) -> LooseThing:
	return _closest(spot, within, func(thing: LooseThing) -> bool: return thing.kind == kind and thing.state == LooseThing.State.RESTING)


func afloat_near(spot: Vector3, within: float, no_longer_than: float) -> LooseThing:
	return _closest(spot, within, func(thing: LooseThing) -> bool: return thing.state == LooseThing.State.AFLOAT and thing.has_been_in_the_water_for < no_longer_than)


func answers_a_hit(middle: Callable, reach: float, reaction: Callable) -> void:
	_targets.append({"middle": middle, "reach": reach, "reaction": reaction, "rests": 0.0})


func drop_apples_from(foot: Vector3) -> int:
	var left: int = _apples_left.get(foot, APPLES_ON_A_TREE)
	var falling: int = mini(left, APPLES_FALL_BY)
	_apples_left[foot] = left - falling
	for i: int in falling:
		var out: Vector2 = Vector2.from_angle((left - i) * 2.4) * lerpf(CROWN_REACH.x, CROWN_REACH.y, fmod(left * 0.37 + i * 0.5, 1.0))
		var apple: LooseThing = _add(&"apple")
		apple.position = foot + Vector3(out.x, FALLS_FROM + i * 0.35, out.y)
		apple.home = foot + Vector3(out.x, 0.0, out.y)
		apple.let_go(Vector3(out.x, 0.0, out.y) * 0.4)
	return falling


func _add(kind: StringName) -> LooseThing:
	var thing: LooseThing = LooseThing.of(kind, place, all.size())
	add_child(thing)
	all.append(thing)
	thing.splashed.connect(splashed.emit)
	thing.skipped.connect(skipped.emit)
	thing.knocked.connect(knocked.emit)
	thing.landed.connect(landed.emit)
	thing.washed_away.connect(_follow_the_river_out_of_sight)
	return thing


func _closest(spot: Vector3, within: float, suits: Callable) -> LooseThing:
	var closest: LooseThing = null
	for thing: LooseThing in all:
		if suits.call(thing) and thing.position.distance_to(spot) < within:
			closest = thing
			within = thing.position.distance_to(spot)
	return closest


func _hit_what_it_meets(thing: LooseThing) -> void:
	for target: Dictionary in _targets:
		if float(target["rests"]) <= 0.0 and thing.position.distance_to((target["middle"] as Callable).call()) < float(target["reach"]):
			target["rests"] = TARGET_FORGETS_IN
			thing.velocity *= LooseThing.WALL_BOUNCE
			(target["reaction"] as Callable).call()
			hit_something.emit(thing)


func _follow_the_river_out_of_sight(thing: LooseThing) -> void:
	thing.state = LooseThing.State.HELD
	thing.visible = false
	_washed_away.append(thing)


func _bring_back_what_the_river_took() -> void:
	for thing: LooseThing in _washed_away.duplicate():
		if _postman.global_position.distance_to(thing.home) > NOBODY_LOOKS_FROM:
			_washed_away.erase(thing)
			thing.visible = true
			thing.lie_at(Vector2(thing.home.x, thing.home.z))
