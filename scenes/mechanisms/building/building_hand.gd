class_name BuildingHand
extends Node3D

signal took
signal placed
signal tied
signal refused

const REACH: float = 1.6
const LOOKS_AHEAD: float = 0.8
const NEAREST_AIM: float = 1.1
const FARTHEST_AIM: float = 3.0
const DRAWN_TO_A_NEIGHBOUR: float = 1.15
const PREFERS_WHAT_TURNS: float = 0.2
const GRID: float = 0.125
const TIES_WITHIN: float = 1.5
const HELD_AT: Vector3 = Vector3(0.0, 0.92, 0.42)
const GRIPS: Dictionary = {
	MachinePart.SHAFT: 0.3, MachinePart.BIG_COG: 0.5, MachinePart.SMALL_COG: 0.2, MachinePart.PULLEY: 0.3, MachinePart.CRANK: 0.2, PartShapes.ROPE: 0.17,
}

var machine: Machine
var pieces: Array[BuildingPiece] = []
var lines: Array[RopeLine] = []
var held: BuildingPiece
var tied_from: Variant = null
var is_busy: bool = false
var may_stand: Callable = func(_part: MachinePart) -> bool: return true

var _postman: Postman
var _camera: FreeCamera
var _arms: HoldingArms
var _sketch: PencilSketch = PencilSketch.new()
var _unrolled: RopeLine = RopeLine.new()
var _plan: MachinePart
var _chosen: BuildingPiece


static func of(postman: Postman, camera: FreeCamera, built: Machine) -> BuildingHand:
	var hand: BuildingHand = BuildingHand.new()
	hand.name = "BuildingHand"
	hand._postman = postman
	hand._camera = camera
	hand.machine = built
	return hand


func _ready() -> void:
	_arms = HoldingArms.of(_postman)
	add_child(_sketch)
	add_child(_unrolled)


func lay(kind: StringName, where: Vector3, turned: float) -> void:
	var piece: BuildingPiece = BuildingPiece.of(kind)
	piece.lie_at(where, turned)
	add_child(piece)
	pieces.append(piece)


func use() -> bool:
	if is_busy:
		return true
	if held == null:
		return _take_what_is_at_hand()
	if held.kind == PartShapes.ROPE:
		_tie_or_put_down()
	elif _plan != null:
		_place(_plan)
	else:
		refused.emit()
	return true


func let_go() -> bool:
	if tied_from != null:
		tied_from = null
		return true
	if held == null or is_busy:
		return false
	_put_down_ahead()
	return true


func _process(delta: float) -> void:
	for line: RopeLine in lines:
		line.follow(machine.speed_of(line.rope.from), delta)
	_plan = _where_it_would_go() if held != null and held.kind != PartShapes.ROPE and not is_busy else null
	_sketch.draw(_plan, _plan != null and machine.touches_something(_plan))
	_unroll()
	_show_what_is_at_hand()


func at_hand() -> Node3D:
	var here: Vector2 = _ground_of(_postman.global_position)
	var ahead: Vector2 = just_ahead()
	var nearest: Node3D = null
	for candidate: Node3D in _what_can_be_taken():
		if candidate.gap_to(here) < REACH and (nearest == null or candidate.gap_to(ahead) < nearest.gap_to(ahead)):
			nearest = candidate
	return nearest


func end_at_hand() -> Variant:
	var hand: Vector2 = just_ahead()
	var nearest: Variant = null
	for end: Variant in machine.parts + machine.points:
		var is_an_end: bool = end is PullPoint or (end as MachinePart).kind in [MachinePart.PULLEY, MachinePart.CRANK]
		var fits: bool = is_an_end if tied_from == null else MachineRope.between(tied_from, end) != null
		var gap: float = MachineRope.place_of(end).distance_to(hand)
		if fits and gap < TIES_WITHIN and (nearest == null or gap < MachineRope.place_of(nearest).distance_to(hand)):
			nearest = end
	return nearest


func just_ahead() -> Vector2:
	return _ground_of(_postman.global_position) + _looking() * LOOKS_AHEAD


func aim() -> Vector2:
	var far: float = clampf(FreeCamera.LOOK_HEIGHT / maxf(tan(_camera.pitch), 0.01), NEAREST_AIM, FARTHEST_AIM)
	return _ground_of(_postman.global_position) + _looking() * far


func plan() -> MachinePart:
	return _plan


func _where_it_would_go() -> MachinePart:
	var wanted: Vector2 = aim()
	var best: MachinePart = null
	var best_gap: float = DRAWN_TO_A_NEIGHBOUR
	for place: MachinePart in machine.places_for(held.kind):
		var gap: float = place.spot.distance_to(wanted)
		if gap - PREFERS_WHAT_TURNS < best_gap and may_stand.call(place):
			gap -= PREFERS_WHAT_TURNS if _would_turn(place) else 0.0
			if gap < best_gap:
				best = place
				best_gap = gap
	if best != null:
		return best
	var alone: MachinePart = MachinePart.of(held.kind, wanted.snappedf(GRID), _the_way_it_faces_alone())
	return alone if machine.has_room_for(alone) and may_stand.call(alone) else null


func _would_turn(place: MachinePart) -> bool:
	return machine.parts.any(func(part: MachinePart) -> bool: return part.is_turning() and MachineJoints.passed_on(part, place) != 0.0)


func _what_can_be_taken() -> Array:
	return pieces.filter(func(piece: BuildingPiece) -> bool: return piece != held) + lines


func _take_what_is_at_hand() -> bool:
	var thing: Node3D = at_hand()
	if thing == null:
		return false
	_postman.turn_to(thing.global_position if thing is BuildingPiece else _postman.global_position + _ahead())
	if thing is RopeLine:
		_take(_coil_up(thing as RopeLine, _postman.global_position + _ahead() + Vector3.UP))
	else:
		_take(thing as BuildingPiece)
	return true


func _take(piece: BuildingPiece) -> void:
	if piece.part != null:
		for rope: MachineRope in machine.take_away(piece.part):
			var line: RopeLine = lines.filter(func(one: RopeLine) -> bool: return one.rope == rope)[0]
			_coil_up(line, Vector3(piece.position.x, 0.0, piece.position.z) + _sideways() * (0.5 + 0.3 * lines.size()))
		piece.come_off()
	held = piece
	is_busy = true
	piece.reparent(_postman.character())
	_arms.half_width = GRIPS[piece.kind]
	_arms.is_holding = true
	took.emit()
	await piece.move_to(Transform3D(Basis.IDENTITY if piece.kind == MachinePart.SHAFT else Basis(Vector3.UP, -PI * 0.5), HELD_AT)).finished
	is_busy = false


func _place(where: MachinePart) -> void:
	var piece: BuildingPiece = held
	is_busy = true
	held = null
	_postman.turn_to(Vector3(where.spot.x, 0.0, where.spot.y))
	piece.reparent(self)
	_arms.is_holding = false
	await piece.move_to(where.standing()).finished
	piece.stand_as(where)
	machine.add(where)
	is_busy = false
	placed.emit()


func _put_down_ahead() -> void:
	var piece: BuildingPiece = held
	held = null
	_arms.is_holding = false
	piece.reparent(self)
	piece.lie_at(_postman.global_position + _ahead() * 0.9, _camera.yaw)


func _tie_or_put_down() -> void:
	var end: Variant = end_at_hand()
	if end == null:
		if tied_from == null:
			_put_down_ahead()
		else:
			refused.emit()
	elif tied_from == null:
		tied_from = end
		tied.emit()
	else:
		_tie(MachineRope.between(tied_from, end))


func _tie(rope: MachineRope) -> void:
	tied_from = null
	pieces.erase(held)
	held.queue_free()
	held = null
	_arms.is_holding = false
	var line: RopeLine = RopeLine.of(rope)
	add_child(line)
	lines.append(line)
	machine.tie(rope)
	tied.emit()


func _coil_up(line: RopeLine, where: Vector3) -> BuildingPiece:
	if line.rope in machine.ropes:
		machine.untie(line.rope)
	lines.erase(line)
	line.queue_free()
	lay(PartShapes.ROPE, where, 0.0)
	return pieces.back()


func _unroll() -> void:
	_unrolled.visible = tied_from != null and held != null
	if not _unrolled.visible:
		return
	var from: Vector3 = RopeLine.end_of(tied_from)
	if MachineRope.place_of(tied_from).distance_to(_ground_of(_postman.global_position)) > MachineRope.LONGEST:
		tied_from = null
		refused.emit()
		return
	var end: Variant = end_at_hand()
	_unrolled.stretch([[from, RopeLine.end_of(end) if end != null else held.global_position]])


func _show_what_is_at_hand() -> void:
	var thing: Node3D = at_hand() if held == null and not is_busy else null
	var piece: BuildingPiece = thing as BuildingPiece
	if piece != _chosen:
		if is_instance_valid(_chosen):
			_chosen.shine(false)
		if piece != null:
			piece.shine(true)
		_chosen = piece


func _looking() -> Vector2:
	return Vector2(-sin(_camera.yaw), -cos(_camera.yaw))


func _ahead() -> Vector3:
	return Vector3(_looking().x, 0.0, _looking().y)


func _sideways() -> Vector3:
	return _ahead().cross(Vector3.UP)


func _the_way_it_faces_alone() -> Vector2:
	var looks_east_or_west: bool = absf(_looking().x) > absf(_looking().y)
	var welcomes_a_rope: bool = held.kind in [MachinePart.PULLEY, MachinePart.CRANK]
	return Vector2.RIGHT if looks_east_or_west != welcomes_a_rope else Vector2.DOWN


static func _ground_of(spot: Vector3) -> Vector2:
	return Vector2(spot.x, spot.z)
