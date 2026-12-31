class_name PlayingHand
extends BoneAttachment3D

signal took(thing: LooseThing)

const HAND: String = "mixamorig_LeftHand"
const IN_THE_PALM: float = 0.12
const REACH: float = 1.15
const GRASPS_AT: float = 0.62
const STANDS_UP_IN: float = 0.45
const BEFORE_THE_BELT: Vector3 = Vector3(0.2, 0.75, 0.38)
const HELD_LIKE: Dictionary = {&"stick": Vector3(-2.0, 0.0, 0.0)}
const PUTS_DOWN_AHEAD: float = 0.5
const DRAWS_BACK_IN: float = 0.3
const SWINGS_IN: float = 0.17
const FOLLOWS_THROUGH_IN: float = 0.2
const COMES_BACK_IN: float = 0.35
const TWIST: float = 0.55
const THROW_SPEED: float = 7.2
const WALK_HELPS: float = 0.6
const LEVEL_LOOK_LIFTS: float = 0.55
const LOOKING_DOWN_LOWERS: float = 0.8
const LOFT: Vector2 = Vector2(0.08, 0.85)
const LOOKS_AT_ITS_FEET: float = 0.8

var held: LooseThing
var is_busy: bool = false

var _just_thrown: LooseThing
var _postman: Postman
var _camera: FreeCamera
var _things: LooseThings
var _arm: ThrowingArm


static func of(postman: Postman, camera: FreeCamera, things: LooseThings) -> PlayingHand:
	var hand: PlayingHand = PlayingHand.new()
	hand.name = "PlayingHand"
	hand._postman = postman
	hand._camera = camera
	hand._things = things
	var skeleton: Skeleton3D = postman.character().skeleton()
	hand._arm = ThrowingArm.of(skeleton)
	hand.bone_name = HAND
	skeleton.add_child(hand)
	return hand


func at_hand() -> LooseThing:
	return null if held != null or is_busy or _postman.swimming else _things.nearest(_postman.global_position, REACH)


func use() -> bool:
	if held != null:
		if _camera.pitch > LOOKS_AT_ITS_FEET:
			_put_down()
		else:
			_throw()
		return true
	var thing: LooseThing = at_hand()
	if thing != null:
		_take(thing)
	return thing != null


func worth_a_look() -> LooseThing:
	if _just_thrown != null and _just_thrown.state in [LooseThing.State.FLYING, LooseThing.State.SINKING]:
		return _just_thrown
	return at_hand()


func drop() -> void:
	if held != null and not is_busy:
		_release(Vector3.ZERO)
		_arm.is_holding = false


func _physics_process(_delta: float) -> void:
	if _postman.swimming:
		drop()


func _take(thing: LooseThing) -> void:
	is_busy = true
	await _bend_toward(func() -> Vector3: return thing.global_position)
	thing.state = LooseThing.State.HELD
	held = thing
	thing.reparent(self, false)
	thing.transform = Transform3D(Basis.from_euler(HELD_LIKE.get(thing.kind, Vector3.ZERO)), Vector3.UP * IN_THE_PALM).scaled(Vector3.ONE / (get_parent() as Skeleton3D).global_basis.get_scale().x)
	_arm.hand_at = ThrowingArm.HOLDS
	_arm.is_holding = true
	_stand_again()
	took.emit(thing)


func _put_down() -> void:
	is_busy = true
	var ahead: Vector3 = _postman.global_position + _postman.character().global_basis.z * PUTS_DOWN_AHEAD
	await _bend_toward(func() -> Vector3: return Vector3(ahead.x, _things.place.ground_under(ahead + Vector3.UP * 0.3) + held.radius(), ahead.z))
	_release(Vector3.ZERO)
	_arm.is_holding = false
	_stand_again()


func _bend_toward(spot: Callable) -> void:
	_postman.controlled = false
	_postman.walk_direction = Vector3.ZERO
	_postman.turn_to(spot.call())
	_postman.bend_down()
	var stoop: Tween = create_tween()
	stoop.tween_method(func(_share: float) -> void: _arm.reaches_for = spot.call(), 0.0, 1.0, GRASPS_AT)
	await stoop.finished


func _stand_again() -> void:
	var from: Vector3 = _arm.reaches_for
	_postman.straighten_up()
	_postman.controlled = true
	var rise: Tween = create_tween()
	rise.tween_method(func(share: float) -> void: _arm.reaches_for = from.lerp(_postman.character().to_global(BEFORE_THE_BELT), share), 0.0, 1.0, STANDS_UP_IN).set_trans(Tween.TRANS_SINE)
	await rise.finished
	_arm.reaches_for = Vector3.INF
	is_busy = false


func _throw() -> void:
	is_busy = true
	var way: Vector3 = Vector3(-sin(_camera.yaw), 0.0, -cos(_camera.yaw))
	_postman.turn_to(_postman.global_position + way)
	await _swing_the_arm(ThrowingArm.DRAWN_BACK, TWIST, DRAWS_BACK_IN, Tween.EASE_IN_OUT).finished
	await _swing_the_arm(ThrowingArm.LETS_GO, -TWIST, SWINGS_IN, Tween.EASE_IN).finished
	var loft: float = clampf(LEVEL_LOOK_LIFTS - _camera.pitch * LOOKING_DOWN_LOWERS, LOFT.x, LOFT.y)
	_release((way * cos(loft) + Vector3.UP * sin(loft)) * THROW_SPEED + _postman.velocity * WALK_HELPS)
	await _swing_the_arm(ThrowingArm.FOLLOWS_THROUGH, -TWIST * 1.2, FOLLOWS_THROUGH_IN, Tween.EASE_OUT).finished
	_arm.is_holding = false
	await _swing_the_arm(ThrowingArm.HOLDS, 0.0, COMES_BACK_IN, Tween.EASE_IN_OUT).finished
	is_busy = false


func _swing_the_arm(hand: Vector3, turned: float, seconds: float, ease_type: Tween.EaseType) -> Tween:
	var swing: Tween = create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(ease_type)
	swing.tween_property(_arm, "hand_at", hand, seconds)
	swing.tween_property(_arm, "turned", turned, seconds)
	return swing


func _release(with: Vector3) -> void:
	var thing: LooseThing = held
	held = null
	var spot: Vector3 = thing.global_position
	thing.reparent(_things, false)
	thing.transform = Transform3D(Basis.IDENTITY, spot)
	thing.let_go(with)
	_just_thrown = thing
