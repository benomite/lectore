class_name Machine
extends RefCounted

signal set_going
signal stalled

const WHEEL_SPEED: float = 1.1
const STRENGTH: float = 1.0
const GETS_GOING: float = 0.7
const GIVES_UP: float = 2.5
const SLACK: float = 0.001
const SHUDDER: float = 0.05
const SHUDDER_PULSE: float = 11.0

var wheel: MachinePart
var parts: Array[MachinePart] = []
var ropes: Array[MachineRope] = []
var points: Array[PullPoint] = []
var strain: float = 0.0
var is_jammed: bool = false
var speed: float = WHEEL_SPEED

var _shudder: float = 0.0
var _seconds: float = 0.0


func _init(wheel_axle: MachinePart) -> void:
	wheel = wheel_axle
	parts.append(wheel)
	connect_everything()


func add(part: MachinePart) -> void:
	parts.append(part)
	connect_everything()


func take_away(part: MachinePart) -> Array[MachineRope]:
	var fallen: Array[MachineRope] = ropes_on(part)
	ropes = ropes.filter(func(rope: MachineRope) -> bool: return rope not in fallen)
	parts.erase(part)
	part.ratio = 0.0
	connect_everything()
	return fallen


func tie(rope: MachineRope) -> void:
	ropes.append(rope)
	connect_everything()


func untie(rope: MachineRope) -> void:
	ropes.erase(rope)
	connect_everything()


func ropes_on(end: Variant) -> Array[MachineRope]:
	return ropes.filter(func(rope: MachineRope) -> bool: return rope.holds(end))


func is_blocked() -> bool:
	return is_jammed or strain > STRENGTH + SLACK


func speed_of(part: MachinePart) -> float:
	return speed * part.ratio


func connect_everything() -> void:
	var was_blocked: bool = is_blocked()
	var turning_before: int = _turning().size()
	for part: MachinePart in parts:
		part.ratio = 0.0
	is_jammed = false
	wheel.ratio = 1.0
	var reached: Array[MachinePart] = [wheel]
	while not reached.is_empty():
		_pass_the_motion_on(reached.pop_front(), reached)
	strain = _weigh()
	if is_blocked() and not was_blocked:
		stalled.emit()
	elif not is_blocked() and _turning().size() > turning_before:
		set_going.emit()


func advance(seconds: float) -> void:
	speed = move_toward(speed, 0.0 if is_blocked() else WHEEL_SPEED, (GIVES_UP if is_blocked() else GETS_GOING) * seconds)
	var turn: float = speed * seconds + _strain_against_the_load(seconds)
	for part: MachinePart in parts:
		part.angle += turn * part.ratio
	for point: PullPoint in points:
		point.pulled = 0.0
	for rope: MachineRope in ropes:
		if rope.pulled != null:
			var toward_the_point: float = MachineJoints.bearing(rope.from, rope.from.spot.direction_to(rope.pulled.spot))
			rope.pulled.pulled = maxf(rope.pulled.pulled, 0.5 - 0.5 * cos(rope.from.angle - toward_the_point))


func _strain_against_the_load(seconds: float) -> float:
	_seconds += seconds
	var before: float = _shudder
	_shudder = SHUDDER * absf(sin(_seconds * SHUDDER_PULSE)) * (0.6 + 0.4 * sin(_seconds * 1.7)) if is_blocked() and speed == 0.0 else 0.0
	return _shudder - before


func places_for(kind: StringName) -> Array[MachinePart]:
	var places: Array[MachinePart] = []
	for part: MachinePart in parts:
		places.append_array(MachineJoints.places_for(kind, part))
	return places.filter(has_room_for)


func has_room_for(part: MachinePart) -> bool:
	return not parts.any(func(other: MachinePart) -> bool: return MachineJoints.overlap(part, other))


func touches_something(part: MachinePart) -> bool:
	return parts.any(func(other: MachinePart) -> bool: return other != part and MachineJoints.passed_on(other, part) != 0.0)


func _turning() -> Array[MachinePart]:
	return parts.filter(func(part: MachinePart) -> bool: return part.is_turning())


func _pass_the_motion_on(from: MachinePart, reached: Array[MachinePart]) -> void:
	for to: MachinePart in parts:
		if to == from:
			continue
		var touching: float = MachineJoints.passed_on(from, to)
		var passed: float = touching if touching != 0.0 else (1.0 if _are_belted(from, to) else 0.0)
		if passed == 0.0:
			continue
		if to.is_turning():
			is_jammed = is_jammed or absf(to.ratio - from.ratio * passed) > SLACK
			continue
		to.ratio = from.ratio * passed
		if touching != 0.0:
			MachineJoints.mesh_the_teeth(from, to)
		reached.append(to)


func _are_belted(one: MachinePart, other: MachinePart) -> bool:
	return ropes.any(func(rope: MachineRope) -> bool: return rope.pulled == null and rope.holds(one) and rope.holds(other))


func _weigh() -> float:
	var all: float = 0.0
	for part: MachinePart in parts:
		all += part.weight * absf(part.ratio)
	for rope: MachineRope in ropes:
		if rope.pulled != null:
			all += rope.pulled.weight * absf(rope.from.ratio)
	return all
