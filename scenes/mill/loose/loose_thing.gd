class_name LooseThing
extends Node3D

signal splashed(thing: LooseThing)
signal skipped(thing: LooseThing)
signal knocked(thing: LooseThing, force: float)
signal landed(thing: LooseThing, force: float)
signal washed_away(thing: LooseThing)

enum State { RESTING, HELD, FLYING, AFLOAT, SINKING, CARRIED }

const NATURES: Dictionary = {
	&"apple": {"radius": 0.08, "floats": true, "bounce": 0.32, "rolls": true},
	&"pebble": {"radius": 0.05, "floats": false, "bounce": 0.22, "rolls": true},
	&"stick": {"radius": 0.03, "floats": true, "bounce": 0.2, "rolls": false},
	&"flower": {"radius": 0.03, "floats": true, "bounce": 0.0, "rolls": false},
}
const GRAVITY: float = 9.8
const FELT_LANDING: float = 0.9
const WALL_BOUNCE: float = 0.35
const TOP_OF_A_SOLID: float = 0.6
const ROLLS_OFF_AT: float = 1.3
const KEPT_ON_LANDING: float = 0.7
const ROLL_FRICTION: float = 1.6
const DRAG_FRICTION: float = 7.0
const STANDS_STILL_UNDER: float = 0.06
const TUMBLE: float = 7.0
const LIES_DOWN_IN: float = 9.0
const SKIPS_FROM: float = 3.8
const STEEPEST_SKIP: float = 1.15
const SKIP_LIFT: float = 0.42
const SKIP_KEEPS: float = 0.8
const TAKES_THE_CURRENT_IN: float = 1.3
const RIDES_ABOVE: float = 0.3
const BUOYANCY: float = 30.0
const WATER_DAMPING: float = 3.5
const BOB: float = 0.012
const SINK_SPEED: float = 0.7
const AGROUND: float = 0.5
const LOOKS_FOR_WATER_EVERY: float = 0.5
const OUT_OF_SIGHT: float = 75.0

var kind: StringName
var place: LoosePlace
var state: State = State.RESTING
var velocity: Vector3 = Vector3.ZERO
var home: Vector3
var has_been_in_the_water_for: float = 0.0

var _nature: Dictionary
var _figure: Node3D
var _passage: WaterPassage
var _heading: float = 0.0
var _until_it_looks_for_water: float = 0.0


static func of(what: StringName, where: LoosePlace, chance: int) -> LooseThing:
	var thing: LooseThing = LooseThing.new()
	thing.kind = what
	thing.name = String(what).capitalize()
	thing.place = where
	thing._nature = NATURES[what]
	thing._heading = chance * 2.4
	thing._until_it_looks_for_water = fmod(chance * 0.13, LOOKS_FOR_WATER_EVERY)
	thing._figure = LooseShapes.of(what, chance)
	thing.add_child(thing._figure)
	return thing


func radius() -> float:
	return _nature["radius"]


func floats() -> bool:
	return _nature["floats"]


func lie_at(spot: Vector2) -> void:
	var ground: float = place.ground_under(Vector3(spot.x, INF, spot.y))
	position = Vector3(spot.x, ground + radius(), spot.y)
	home = position
	velocity = Vector3.ZERO
	state = State.RESTING
	_figure.basis = _lying()


func let_go(with: Vector3) -> void:
	velocity = with
	state = State.FLYING


func is_at_hand(feet: Vector3, arm: float) -> bool:
	if state in [State.HELD, State.CARRIED, State.FLYING]:
		return false
	return Vector2(position.x - feet.x, position.z - feet.z).length() < arm and absf(position.y - feet.y) < arm


func _physics_process(delta: float) -> void:
	advance(delta)


func advance(seconds: float) -> void:
	match state:
		State.RESTING:
			_wait_for_the_water(seconds)
		State.FLYING:
			_fly(seconds)
		State.AFLOAT:
			_drift(seconds)
		State.SINKING:
			_sink(seconds)
		State.CARRIED:
			_follow_the_passage(seconds)


func _wait_for_the_water(seconds: float) -> void:
	_until_it_looks_for_water -= seconds
	if _until_it_looks_for_water > 0.0 or not floats():
		return
	_until_it_looks_for_water = LOOKS_FOR_WATER_EVERY
	if place.water_level_at(_spot()) > position.y + radius():
		_float()


func _fly(seconds: float) -> void:
	velocity.y -= GRAVITY * seconds
	if _bounces_off_a_solid(seconds):
		return
	position += velocity * seconds
	_tumble(seconds)
	var ground: float = place.ground_under(position)
	var water: float = place.water_level_at(_spot())
	if water > ground + radius() and position.y < water:
		_meet_the_water(water)
	elif position.y - radius() <= ground:
		position.y = ground + radius()
		_meet_the_ground(seconds)


func _bounces_off_a_solid(seconds: float) -> bool:
	var ahead: Vector3 = velocity * seconds
	var hit: Dictionary = place.obstacle_between(get_world_3d(), global_position, global_position + ahead + ahead.normalized() * radius())
	if hit.is_empty():
		return false
	var normal: Vector3 = hit["normal"]
	var force: float = -velocity.dot(normal)
	if normal.y <= TOP_OF_A_SOLID and force < FELT_LANDING and _touches_the_ground():
		velocity = Vector3.ZERO
		state = State.RESTING
	elif normal.y > TOP_OF_A_SOLID:
		var middle: Vector3 = (hit["collider"] as CollisionObject3D).shape_owner_get_owner((hit["collider"] as CollisionObject3D).shape_find_owner(hit["shape"])).global_position
		var off: Vector3 = Vector3(position.x - middle.x, 0.0, position.z - middle.z).normalized()
		velocity = (off if off != Vector3.ZERO else Vector3.RIGHT) * ROLLS_OFF_AT + Vector3.UP * minf(force * WALL_BOUNCE, 2.0)
	else:
		velocity = velocity.bounce(normal) * WALL_BOUNCE
	if force > FELT_LANDING:
		knocked.emit(self, force)
	return true


func _touches_the_ground() -> bool:
	return position.y - radius() <= place.ground_under(position) + radius()


func _meet_the_ground(seconds: float) -> void:
	var force: float = -velocity.y
	if force > FELT_LANDING:
		velocity = Vector3(velocity.x * KEPT_ON_LANDING, force * float(_nature["bounce"]), velocity.z * KEPT_ON_LANDING)
		landed.emit(self, force)
		return
	velocity.y = 0.0
	var pull: Vector3 = place.slope_at(position) * GRAVITY * 0.5 if _nature["rolls"] else Vector3.ZERO
	var friction: float = ROLL_FRICTION if _nature["rolls"] else DRAG_FRICTION
	velocity = (velocity + pull * seconds).move_toward(Vector3.ZERO, friction * seconds)
	if velocity.length() < STANDS_STILL_UNDER and pull.length() <= friction:
		velocity = Vector3.ZERO
		state = State.RESTING


func _meet_the_water(level: float) -> void:
	position.y = level
	var along: float = Vector2(velocity.x, velocity.z).length()
	if kind == &"pebble" and along > SKIPS_FROM and -velocity.y < along * STEEPEST_SKIP:
		velocity = Vector3(velocity.x * SKIP_KEEPS, -velocity.y * SKIP_LIFT, velocity.z * SKIP_KEEPS)
		skipped.emit(self)
		return
	splashed.emit(self)
	if floats():
		_float()
	else:
		state = State.SINKING


func _float() -> void:
	state = State.AFLOAT
	has_been_in_the_water_for = 0.0


func _drift(seconds: float) -> void:
	has_been_in_the_water_for += seconds
	var level: float = place.water_level_at(_spot())
	if level - MillRelief.height_at(_spot()) < radius() * AGROUND:
		let_go(Vector3.ZERO)
		return
	_bob(level, seconds)
	var flow: Vector2 = place.currents.flow_at(_spot())
	var along: Vector2 = Vector2(velocity.x, velocity.z).lerp(flow, minf(1.0, TAKES_THE_CURRENT_IN * seconds))
	if place.depth_at(_spot() + along * seconds) < radius() * AGROUND:
		along = place.into_deeper_water(_spot(), along)
	velocity = Vector3(along.x, velocity.y, along.y)
	position += velocity * seconds
	_heading += (along.length() * 0.5 + 0.05) * seconds
	_lie_flat(seconds)
	_passage = place.currents.passage_from(_spot())
	if _passage != null:
		state = State.CARRIED
	elif absf(position.x) > OUT_OF_SIGHT:
		washed_away.emit(self)


func _bob(level: float, seconds: float) -> void:
	var rides_at: float = level + radius() * RIDES_ABOVE + sin(has_been_in_the_water_for * 2.1 + _heading) * BOB
	velocity.y += ((rides_at - position.y) * BUOYANCY - velocity.y * WATER_DAMPING) * seconds


func _sink(seconds: float) -> void:
	var bed: float = MillRelief.height_at(_spot()) + radius()
	velocity = velocity.lerp(Vector3.DOWN * SINK_SPEED, minf(1.0, 4.0 * seconds))
	position += velocity * seconds
	if position.y <= bed:
		position.y = bed
		velocity = Vector3.ZERO
		state = State.RESTING


func _follow_the_passage(seconds: float) -> void:
	position = _passage.carry(position, seconds)
	_heading += 0.4 * seconds
	_lie_flat(seconds)
	if _passage.is_over:
		let_go(_passage.way_out())


func _tumble(seconds: float) -> void:
	if not _nature["rolls"] and velocity.length() < 1.0:
		_lie_flat(seconds)
		return
	var axis: Vector3 = Vector3.UP.cross(velocity)
	if axis.length() > 0.01:
		var speed: float = minf(velocity.length() / radius(), TUMBLE * 2.0) if _nature["rolls"] else TUMBLE
		_figure.basis = Basis(axis.normalized(), speed * seconds) * _figure.basis


func _lie_flat(seconds: float) -> void:
	_figure.basis = Basis(_figure.basis.get_rotation_quaternion().slerp(_lying().get_rotation_quaternion(), minf(1.0, LIES_DOWN_IN * seconds)))


func _lying() -> Basis:
	return Basis(Vector3.UP, _heading)


func _spot() -> Vector2:
	return Vector2(position.x, position.z)
