class_name BrookHand
extends Node3D

signal took_earth(spot: Vector2)
signal took_stone(spot: Vector2)
signal put_down(spot: Vector2)
signal refused

const LOOKS_AHEAD: float = 1.1
const WORKS_BESIDE_HIM: float = 0.5
const STONE_WITHIN: float = 0.7
const NEAREST_AIM: float = 1.1
const FARTHEST_AIM: float = 1.9
const STOOPS: float = 0.32
const CARRIES_IN: float = 0.3
const HELD_AT: Vector3 = Vector3(0.0, 0.9, 0.42)
const GRIP: float = 0.3
const SOIL: Color = Color(0.72, 0.56, 0.38)
const POINTS_FAINTLY: float = 0.6
const POINTS_CLEARLY: float = 1.0
const DIGS_NEAR_WATER: float = 1.5

var ground: MovingGround
var held: Node3D
var is_busy: bool = false

var _postman: Postman
var _camera: FreeCamera
var _surface: BrookSurface
var _arms: HoldingArms
var _chosen: BrookStone


static func of(postman: Postman, camera: FreeCamera, surface: BrookSurface) -> BrookHand:
	var hand: BrookHand = BrookHand.new()
	hand.name = "BrookHand"
	hand._postman = postman
	hand._camera = camera
	hand._surface = surface
	hand.ground = surface.ground
	return hand


func _ready() -> void:
	_arms = HoldingArms.of(_postman)
	_arms.half_width = GRIP


func strew(stone: BrookStone, spot: Vector2) -> void:
	add_child(stone)
	ground.lay(stone, spot)
	stone.position = stone.rest()


func use() -> void:
	if is_busy or _postman.swimming:
		return
	if held != null:
		_put_down(aim())
		return
	var stone: BrookStone = stone_at_hand()
	if stone != null:
		_take_the_stone(stone)
	elif ground.can_dig(aim()):
		_take_earth(aim())
	else:
		refused.emit()


func stone_at_hand() -> BrookStone:
	var ahead: Vector2 = just_ahead()
	var nearest: BrookStone = null
	for stone: BrookStone in ground.stones:
		var is_closer: bool = nearest == null or stone.spot.distance_to(ahead) < nearest.spot.distance_to(ahead)
		if stone.spot.distance_to(ahead) < STONE_WITHIN and is_closer and not ground.is_covered(stone):
			nearest = stone
	return nearest


func just_ahead() -> Vector2:
	return _here() + _looking() * LOOKS_AHEAD


func aim() -> Vector2:
	return _here() + _looking() * clampf(FreeCamera.LOOK_HEIGHT / maxf(tan(_camera.pitch), 0.01), NEAREST_AIM, FARTHEST_AIM)


func _process(_delta: float) -> void:
	var stone: BrookStone = stone_at_hand() if held == null and not is_busy else null
	if stone != _chosen:
		if _chosen != null:
			_chosen.shine(false)
		if stone != null:
			stone.shine(true)
		_chosen = stone
	_point_at_the_ground()


func _point_at_the_ground() -> void:
	var spot: Vector2 = aim()
	var strength: float = 0.0
	if held != null:
		strength = POINTS_CLEARLY
	elif _chosen == null and not is_busy and minf(BrookPlan.distance_to_water(spot), BrookPlan.distance_to_old_bed(spot)) < DIGS_NEAR_WATER and ground.can_dig(spot):
		strength = POINTS_FAINTLY
	_surface.point_at(spot, MovingGround.STONE_REACH if held is BrookStone else MovingGround.SPADE_REACH * 0.8, strength)


func _take_the_stone(stone: BrookStone) -> void:
	await _stoop_toward(stone.position)
	var spot: Vector2 = stone.spot
	stone.is_held = true
	stone.shine(false)
	ground.lift(stone)
	took_stone.emit(spot)
	await _bring_up(stone)


func _take_earth(spot: Vector2) -> void:
	await _stoop_toward(Vector3(spot.x, ground.height_at(spot), spot.y))
	ground.dig(spot)
	var clod: Node3D = _clod()
	add_child(clod)
	clod.position = Vector3(spot.x, ground.height_at(spot) + 0.15, spot.y)
	took_earth.emit(spot)
	await _bring_up(clod)


func _put_down(spot: Vector2) -> void:
	var there: Vector3 = Vector3(spot.x, ground.height_at(spot) + BrookStone.SITS, spot.y)
	var thing: Node3D = held
	if thing is BrookStone and not ground.can_heap(spot) or not BrookPlan.ground().grow(-1.0).has_point(spot):
		refused.emit()
		return
	await _stoop_toward(there)
	thing.reparent(self)
	_arms.is_holding = false
	held = null
	await _carry(thing, Transform3D(Basis.IDENTITY, there)).finished
	if thing is BrookStone:
		(thing as BrookStone).is_held = false
		ground.lay(thing as BrookStone, spot)
	else:
		thing.queue_free()
		ground.heap(spot)
	put_down.emit(spot)
	_stand_again()


func _stoop_toward(there: Vector3) -> void:
	is_busy = true
	_postman.controlled = false
	_postman.walk_direction = Vector3.ZERO
	_postman.turn_to(there)
	_postman.bend_down()
	await get_tree().create_timer(STOOPS).timeout


func _bring_up(thing: Node3D) -> void:
	held = thing
	_arms.is_holding = true
	thing.reparent(_postman.character())
	_postman.straighten_up()
	await _carry(thing, Transform3D(Basis.IDENTITY, HELD_AT)).finished
	_stand_again()


func _stand_again() -> void:
	_postman.straighten_up()
	_postman.controlled = true
	is_busy = false


func _carry(thing: Node3D, there: Transform3D) -> Tween:
	var from: Transform3D = thing.transform
	var move: Tween = create_tween()
	move.tween_method(func(share: float) -> void: thing.transform = from.interpolate_with(there, share), 0.0, 1.0, CARRIES_IN).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	return move


func _here() -> Vector2:
	return Vector2(_postman.global_position.x, _postman.global_position.z)


func _looking() -> Vector2:
	return Vector2(-sin(_camera.yaw), -cos(_camera.yaw)).rotated(WORKS_BESIDE_HIM)


static func _clod() -> Node3D:
	var soil: Joinery = Joinery.of(Joinery.PLASTER, SOIL)
	for lump: Vector4 in [Vector4(0.0, 0.0, 0.0, 0.2), Vector4(0.15, -0.02, 0.04, 0.14), Vector4(-0.15, -0.03, -0.02, 0.15), Vector4(0.03, 0.08, -0.08, 0.13), Vector4(-0.05, 0.05, 0.11, 0.12)]:
		var ball: SphereMesh = SphereMesh.new()
		ball.radius = lump.w
		ball.height = lump.w * 1.6
		ball.radial_segments = 9
		ball.rings = 5
		soil.piece(ball, Transform3D(Basis(Vector3.UP, lump.x * 20.0), Vector3(lump.x, lump.y, lump.z)))
	return soil.built("Clod")
