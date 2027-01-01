class_name BrookHand
extends Node3D

signal took_the_spade
signal took_earth(spot: Vector2)
signal took_piece(spot: Vector2)
signal put_down(spot: Vector2)

const LOOKS_AHEAD: float = 1.1
const WORKS_BESIDE_HIM: float = 0.5
const WITHIN_REACH: float = 0.75
const NEAREST_AIM: float = 1.1
const FARTHEST_AIM: float = 1.5
const A_SPADE_AWAY: float = 1.1
const STOOPS: float = 0.32
const CARRIES_IN: float = 0.3
const REACHES_OUT_FOR: float = 0.45
const EASY_TO_FIND: float = 0.6
const HELD_AT: Vector3 = Vector3(0.0, 0.9, 0.42)

var ground: MovingGround
var spade: Spade
var held: BrookPiece
var rope: WheelRope
var is_busy: bool = false
var offers: Array[Callable] = []

var _postman: Postman
var _camera: FreeCamera
var _surface: BrookSurface
var _arms: HoldingArms
var _chosen: Node3D
var _had_the_spade_out: bool = false


static func of(postman: Postman, camera: FreeCamera, surface: BrookSurface, spade_to_find: Spade) -> BrookHand:
	var hand: BrookHand = BrookHand.new()
	hand.name = "BrookHand"
	hand._postman = postman
	hand._camera = camera
	hand._surface = surface
	hand.spade = spade_to_find
	hand.ground = surface.ground
	return hand


func _ready() -> void:
	_arms = HoldingArms.of(_postman)
	offers.append(_offer_the_pieces)
	offers.append(_offer_the_spade)


func strew(piece: BrookPiece, spot: Vector2, turned: float = 0.0) -> void:
	add_child(piece)
	ground.lay(piece, spot, turned)
	piece.transform = piece.rest()


func use() -> void:
	if is_busy or _postman.swimming:
		return
	var choice: AtHand = at_hand()
	if choice != null:
		choice.act.call()
	elif held != null:
		_lay_down(aim())
	elif rope != null:
		drop_the_rope()
	elif spade.is_loaded:
		_tip_the_earth_out(aim())
	elif spade.place == Spade.IN_HANDS and ground.can_dig(aim()):
		_dig(aim())


func change_tool() -> void:
	if is_busy or not is_free():
		return
	if spade.place == Spade.ON_HIS_BACK:
		_draw_the_spade()
	elif spade.place == Spade.IN_HANDS:
		_sling_the_spade()


func is_free() -> bool:
	return held == null and rope == null and not spade.is_loaded


func at_hand() -> AtHand:
	var ahead: Vector2 = just_ahead()
	var nearest: AtHand = null
	for offer: Callable in offers:
		for choice: AtHand in offer.call(ahead):
			if choice.gap < WITHIN_REACH and (nearest == null or choice.gap < nearest.gap):
				nearest = choice
	return nearest


func just_ahead() -> Vector2:
	return _here() + _looking() * LOOKS_AHEAD


func aim() -> Vector2:
	if spade.place == Spade.IN_HANDS:
		return _here() + _looking() * A_SPADE_AWAY
	return _here() + _looking() * clampf(FreeCamera.LOOK_HEIGHT / maxf(tan(_camera.pitch), 0.01), NEAREST_AIM, FARTHEST_AIM)


func take(piece: BrookPiece) -> void:
	_begin_to_work_at(AtHand.flat(piece.global_position))
	await _free_both_hands()
	await _stoop_toward(piece.global_position)
	var spot: Vector2 = AtHand.flat(piece.global_position)
	piece.is_held = true
	piece.shine(false)
	if piece is Timber:
		(piece as Timber).pull_pegs()
	if piece in ground.pieces:
		ground.lift(piece)
	took_piece.emit(spot)
	held = piece
	_arms.hold(_arms.before_him)
	piece.reparent(_postman.character())
	_postman.straighten_up()
	await _carry(piece, Transform3D(Basis.IDENTITY, HELD_AT))
	_stand_again()


func hand_over(there: Transform3D, receives: Callable) -> void:
	var piece: BrookPiece = held
	await _stoop_toward(there.origin)
	piece.reparent(self)
	held = null
	_arms.let_go()
	await _carry(piece, there)
	receives.call(piece)
	await _take_the_spade_up_again()
	_stand_again()


func reach_out_to(there: Vector3, answers: Callable) -> void:
	_begin_to_work_at(AtHand.flat(there))
	if spade.place != Spade.IN_HANDS:
		_arms.hold(_arms.before_him)
	answers.call()
	await get_tree().create_timer(REACHES_OUT_FOR).timeout
	if spade.place != Spade.IN_HANDS:
		_arms.let_go()
	_stand_again()


func take_the_rope(found: WheelRope) -> void:
	_begin_to_work_at(AtHand.flat(found.end()))
	await _free_both_hands()
	await _stoop_toward(found.end())
	rope = found
	rope.take(func() -> Vector3: return _postman.character().to_global(HELD_AT))
	_arms.hold(_arms.before_him)
	_stand_again()


func drop_the_rope() -> void:
	rope.lay_down(just_ahead())
	_let_the_rope_go()


func hook_the_rope_to(hook: RopeHook) -> void:
	rope.hook_to(hook)
	_let_the_rope_go()


func _let_the_rope_go() -> void:
	rope = null
	_arms.let_go()
	await _take_the_spade_up_again()
	is_busy = false


func _process(_delta: float) -> void:
	if rope != null and not rope.reaches(_postman.global_position):
		drop_the_rope()
	var choice: AtHand = at_hand() if not is_busy else null
	var shown: Node3D = choice.shown if choice != null else null
	if shown != _chosen:
		if is_instance_valid(_chosen):
			BrookPiece.shine_on(_chosen, false)
		if shown != null:
			BrookPiece.shine_on(shown, true)
		_chosen = shown
	_point_at_the_ground()


func _point_at_the_ground() -> void:
	var works_the_ground: bool = held != null or spade.place == Spade.IN_HANDS and rope == null and (spade.is_loaded or ground.can_dig(aim()))
	_surface.point_at(aim(), held.thick if held != null else MovingGround.SPADE_REACH * 0.8, 1.0 if works_the_ground and _chosen == null and not is_busy else 0.0)


func _offer_the_pieces(ahead: Vector2) -> Array[AtHand]:
	var found: Array[AtHand] = []
	if is_free():
		for piece: BrookPiece in ground.pieces:
			if piece.spot.distance_to(ahead) < WITHIN_REACH * 2.0 and not ground.is_covered(piece):
				found.append(AtHand.of(piece, piece.gap_to(ahead), take.bind(piece)))
	return found


func _offer_the_spade(ahead: Vector2) -> Array[AtHand]:
	if spade.place != Spade.PLANTED or not is_free():
		return []
	return [AtHand.of(spade, AtHand.flat(spade.global_position).distance_to(ahead) * EASY_TO_FIND, _take_the_spade)]


func _take_the_spade() -> void:
	await _stoop_toward(spade.global_position)
	BrookPiece.shine_on(spade, false)
	_arms.hold(spade.grip)
	_postman.straighten_up()
	await spade.draw()
	_stand_again()
	took_the_spade.emit()


func _draw_the_spade() -> void:
	is_busy = true
	_arms.hold(spade.grip)
	await spade.draw()
	is_busy = false


func _sling_the_spade() -> void:
	is_busy = true
	await spade.sling()
	_arms.let_go()
	is_busy = false


func _free_both_hands() -> void:
	_had_the_spade_out = spade.place == Spade.IN_HANDS
	if _had_the_spade_out:
		await spade.sling()


func _take_the_spade_up_again() -> void:
	if _had_the_spade_out:
		_had_the_spade_out = false
		is_busy = true
		_arms.hold(spade.grip)
		await spade.draw()


func _dig(spot: Vector2) -> void:
	_begin_to_work_at(spot)
	_postman.bend_down()
	await spade.thrust_into(_on_the_ground(spot))
	ground.dig(spot)
	took_earth.emit(spot)
	_postman.straighten_up()
	await spade.lift_the_earth()
	_stand_again()


func _tip_the_earth_out(spot: Vector2) -> void:
	_begin_to_work_at(spot)
	await spade.tip_out_over(_on_the_ground(spot))
	ground.heap(spot)
	put_down.emit(spot)
	await spade.carry_again()
	_stand_again()


func _lay_down(spot: Vector2) -> void:
	if not ground.can_heap(spot) or not BrookPlan.ground().grow(-1.0).has_point(spot):
		return
	var turned: float = _camera.yaw - WORKS_BESIDE_HIM
	await hand_over(Transform3D(Basis(Vector3.UP, turned), _on_the_ground(spot) + Vector3.UP * held.sits), func(piece: BrookPiece) -> void:
		piece.is_held = false
		ground.lay(piece, spot, turned)
		if piece is Timber:
			(piece as Timber).drive_pegs()
		put_down.emit(spot))


func _begin_to_work_at(spot: Vector2) -> void:
	is_busy = true
	_postman.controlled = false
	_postman.walk_direction = Vector3.ZERO
	_postman.turn_to(_on_the_ground(spot))


func _stoop_toward(there: Vector3) -> void:
	_begin_to_work_at(AtHand.flat(there))
	_postman.bend_down()
	await get_tree().create_timer(STOOPS).timeout


func _stand_again() -> void:
	_postman.straighten_up()
	_postman.controlled = true
	is_busy = false


func _carry(thing: Node3D, there: Transform3D) -> void:
	var from: Transform3D = thing.transform
	var move: Tween = create_tween()
	move.tween_method(func(share: float) -> void: thing.transform = from.interpolate_with(there, share), 0.0, 1.0, CARRIES_IN).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await move.finished


func _on_the_ground(spot: Vector2) -> Vector3:
	return Vector3(spot.x, ground.height_at(spot), spot.y)


func _here() -> Vector2:
	return AtHand.flat(_postman.global_position)


func _looking() -> Vector2:
	return Vector2(-sin(_camera.yaw), -cos(_camera.yaw)).rotated(WORKS_BESIDE_HIM)
