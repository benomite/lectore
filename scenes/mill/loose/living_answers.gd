class_name LivingAnswers
extends Node

const TREE_CROWN: Dictionary = {"height": 2.3, "reach": 1.35}
const CLOTHES: Dictionary = {"height": 1.1, "reach": 1.0}
const BELL_REACH: float = 0.5
const POT_REACH: float = 0.4
const FROGS_HEAR: float = 4.5
const HENS_JUMP_WITHIN: float = 1.3
const HENS_SEE_AN_APPLE_FROM: float = 6.0
const SNAIL_FEELS: float = 1.5
const DUCKS_SEE_FROM: float = 9.0
const DUCKS_STAY_CURIOUS_FOR: float = 22.0
const LOUISE_SEES_FROM: float = 16.0
const BIG_RIPPLE: float = 0.3
const SKIP_RIPPLE: float = 0.2
const HARD_KNOCK: float = 1.6

var _scene: MillScene
var _things: LooseThings


static func around(scene: MillScene, things: LooseThings) -> LivingAnswers:
	var answers: LivingAnswers = LivingAnswers.new()
	answers.name = "LivingAnswers"
	answers._scene = scene
	answers._things = things
	return answers


func _ready() -> void:
	_things.splashed.connect(_answer_a_splash)
	_things.skipped.connect(_answer_a_skip)
	_things.landed.connect(_answer_a_landing)
	_things.knocked.connect(_answer_a_knock)
	_set_the_targets()


func _process(_delta: float) -> void:
	for hen: Critter in _scene.curiosities.critters(&"hen"):
		var apple: LooseThing = _things.lying_near(hen.global_position, HENS_SEE_AN_APPLE_FROM, &"apple")
		if apple != null:
			hen.come_and_peck(apple.global_position)


func lure_for(duck: Vector3) -> Vector3:
	var afloat: LooseThing = _things.afloat_near(duck, DUCKS_SEE_FROM, DUCKS_STAY_CURIOUS_FOR)
	return afloat.position if afloat != null and MillPlan.distance_to_pond(Vector2(afloat.position.x, afloat.position.z)) < -0.8 else Vector3.INF


func _set_the_targets() -> void:
	var garden: MillGarden = _scene.bank.garden
	for kind: String in MillCuriosities.TREE_SOUNDS:
		if kind == "Poplars":
			continue
		var growth: PaintedGroup = garden.trees[kind]
		for i: int in growth.spots.size():
			var crown: Vector3 = growth.spots[i] + Vector3.UP * TREE_CROWN["height"]
			_things.answers_a_hit(func() -> Vector3: return crown, TREE_CROWN["reach"], func() -> void:
				_scene.sound(&"rustle")
				_scene.curiosities.shake_the_tree(kind, i))
	var washing: WashingLine = _scene.bank.washing
	_things.answers_a_hit(func() -> Vector3: return washing.global_position + Vector3.UP * CLOTHES["height"], CLOTHES["reach"], func() -> void:
		_scene.sound(&"rustle")
		washing.flap())
	var bell: Node3D = _scene.indoors.loft.bell
	_things.answers_a_hit(func() -> Vector3: return bell.global_position + Vector3.DOWN * 0.3, BELL_REACH, _scene.curiosities.ring_the_mill_bell)
	var pot: Node3D = _scene.indoors.kitchen.pot
	_things.answers_a_hit(func() -> Vector3: return pot.global_position + Vector3.DOWN * 0.64, POT_REACH, func() -> void:
		_scene.sound(&"bell_post")
		Stirring.jiggle(pot))


func _answer_a_splash(thing: LooseThing) -> void:
	_scene.sound(&"plop")
	_scene.bank.waters.ripple_from(thing.position, BIG_RIPPLE)
	Stirring.shower(_scene.bank, thing.position, SplashDroplets.WATER_BLUE, true)
	_surprise_the_frogs(thing.position)
	_make_louise_look(thing.position)


func _answer_a_skip(thing: LooseThing) -> void:
	_scene.sound(&"plop")
	_scene.bank.waters.ripple_from(thing.position, SKIP_RIPPLE)
	_make_louise_look(thing.position)


func _answer_a_landing(thing: LooseThing, force: float) -> void:
	if force > HARD_KNOCK:
		_scene.sound(&"step")
	_scene.bank.flock.startle(thing.position)
	for hen: Critter in _scene.curiosities.critters(&"hen"):
		if hen.global_position.distance_to(thing.position) < HENS_JUMP_WITHIN and not hen.is_hopping():
			_scene.sound(&"cluck")
			hen.hop()
	for snail: Critter in _scene.curiosities.critters(&"snail"):
		if snail.global_position.distance_to(thing.position) < SNAIL_FEELS:
			snail.tuck_in()


func _answer_a_knock(thing: LooseThing, force: float) -> void:
	if force > HARD_KNOCK:
		_scene.sound(&"knock")
	_make_louise_look(thing.position)


func _surprise_the_frogs(spot: Vector3) -> void:
	for frogs: Critter in _scene.curiosities.critters(&"frogs"):
		if frogs.global_position.distance_to(spot) < FROGS_HEAR and not frogs.is_hopping():
			_scene.sound(&"croak")
			frogs.hop()


func _make_louise_look(spot: Vector3) -> void:
	if _scene.louise.global_position.distance_to(spot) < LOUISE_SEES_FROM:
		_scene.louise.watch(spot)
