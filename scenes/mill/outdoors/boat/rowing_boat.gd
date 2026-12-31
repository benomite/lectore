class_name RowingBoat
extends Node3D

const LENGTH: float = 2.7
const BEAM: float = 1.15
const DEPTH: float = 0.42
const RIBS: int = 14
const FLOOR: float = 0.19
const FLOOR_PLANKS: int = 13
const FLOATS_FROM: float = 0.85
const DRAUGHT: float = 0.12
const LEANS_LEFT: float = 0.075

const THRUST: float = 2.6
const DRAG: float = 0.5
const TURNS_AT: float = 1.05
const TURN_EASE: float = 1.8
const HARD_TURN: float = 1.1
const OAR_THAT_BACKS: float = -0.55
const CLEAR_OF_THE_BANK: float = -0.75
const CLEAR_OF_THE_ISLAND: float = 1.0
const CLEAR_OF_THE_JETTY: float = 0.12
const TAPERS_BY: float = 0.5
const HULL_ENDS: Array[float] = [-1.15, -0.55, 0.0, 0.55, 1.15]
const PUSHED_OFF_AT: float = 0.35

const BENCH: float = 0.24
const STERN_BENCH: float = -0.85
const STANDS: Vector3 = Vector3(0.0, FLOOR + 0.02, 0.05)
const HIPS: Vector3 = Vector3(0.0, 0.43, 0.24)
const FOOT: Vector3 = Vector3(0.12, 0.3, -0.24)
const ROWLOCK: Vector3 = Vector3(BEAM * 0.47, DEPTH + 0.08, -0.05)
const REACHES_FORWARD: float = 0.62
const LEANS_BACK: float = -0.24
const SITS_UPRIGHT: float = 0.12
const LOOKS_OVER_THE_SHOULDER: float = 1.05
const LOOKS_EVERY: float = 6.5

const STEP_SECONDS: float = 0.7
const STEP_HEIGHT: float = 0.32
const SIT_SECONDS: float = 0.55
const WEIGHT: float = 0.55
const SPRING: float = 26.0
const DAMPING: float = 3.2
const WAKE_EVERY: float = 0.55
const REACH_OF_A_STEP: float = 2.6
const DUCKS_KEEP_AWAY: float = 1.45
const KEEL_ENDS: float = 0.75
const CLEAR_OF_THE_HULL: Array[float] = [1.7, 2.1, 2.6]

signal stroked
signal rippled(spot: Vector3)

var works: MillWorks
var rower: Postman
var speed: float = 0.0
var is_stepping: bool = false
var stroke: RowingStroke = RowingStroke.new()

var _solid: StaticBody3D
var _oars: Array[Oar] = []
var _strengths: Array[float] = [1.0, 1.0]
var _body: RowingBody
var _turning: float = 0.0
var _time: float = 0.0
var _roll: float = 0.0
var _roll_speed: float = 0.0
var _next_wake: float = 0.0


func _init(mill_works: MillWorks) -> void:
	works = mill_works


func _ready() -> void:
	add_child(_hull())
	add_child(_floor())
	add_child(Joinery.of(Joinery.WOOD, Joinery.PALE_WOOD).board(Vector3(BEAM * 0.86, 0.05, 0.3), Vector3(0.0, 0.28, BENCH)) \
			.board(Vector3(BEAM * 0.6, 0.05, 0.26), Vector3(0.0, 0.28, STERN_BENCH)).built("Benches"))
	for side: float in [-1.0, 1.0]:
		var oar: Oar = Oar.on(side, ROWLOCK * Vector3(side, 1.0, 1.0))
		add_child(oar)
		_oars.append(oar)
	_solid = Solids.furniture(self, [Solids.box(Vector3(BEAM * 0.8, 1.2, LENGTH * 0.85))])
	_settle(0.0)


func _physics_process(delta: float) -> void:
	_time += delta
	_solid.collision_layer = 0 if is_boarded() else Solids.FURNITURE
	steer(_wanted_way() if is_boarded() and not is_stepping else Vector2.ZERO, delta)
	_settle(delta)
	if is_boarded() and not is_stepping:
		_carry_the_rower()


func is_afloat() -> bool:
	return works.pond_level > FLOATS_FROM


func is_boarded() -> bool:
	return rower != null


func board(postman: Postman) -> void:
	rower = postman
	is_stepping = true
	rower.controlled = false
	rower.walk_direction = Vector3.ZERO
	rower.set_physics_process(false)
	_body = RowingBody.of(rower.character().skeleton())
	await _step_across(rower.global_position, func() -> Vector3: return to_global(STANDS))
	_take_the_weight(0.6)
	rower.character().take_pose(&"stand")
	rower.character().face(-global_basis.z)
	await _change_seat(1.0)
	is_stepping = false


func leave() -> void:
	if is_stepping:
		return
	is_stepping = true
	var ashore: Vector2 = landing()
	var ground: Vector3 = MillRelief.on_walkway(Vector3(ashore.x, 0.0, ashore.y))
	rower.character().face(ground - global_position)
	await _change_seat(0.0)
	_take_the_weight(-0.4)
	await _step_across(rower.global_position, func() -> Vector3: return ground)
	_body.queue_free()
	rower.character().take_pose(&"stand")
	rower.set_physics_process(true)
	rower.controlled = true
	rower = null
	is_stepping = false


func landing() -> Vector2:
	var here: Vector2 = _spot()
	var nearest: Vector2 = here + Vector2(global_basis.x.x, global_basis.x.z) * BEAM
	var shortest: float = REACH_OF_A_STEP
	for i: int in 32:
		for reach: float in CLEAR_OF_THE_HULL:
			var around: Vector2 = here + Vector2.from_angle(TAU * i / 32) * reach
			if reach <= shortest and MillRelief.walk_height_at(around) > works.pond_level + 0.05:
				shortest = reach
				nearest = around
	return nearest


func let_pass(swimmer: Vector2, open_water: Vector2, seconds: float) -> Vector2:
	var keel: Vector2 = Vector2(sin(rotation.y), cos(rotation.y)) * KEEL_ENDS
	var nearest: Vector2 = Geometry2D.get_closest_point_to_segment(swimmer, _spot() - keel, _spot() + keel)
	if swimmer.distance_to(nearest) >= DUCKS_KEEP_AWAY:
		return swimmer
	var aside: Vector2 = nearest.direction_to(swimmer) + open_water * seconds
	return swimmer.move_toward(nearest + aside.normalized() * DUCKS_KEEP_AWAY, PondDucks.HURRIES_AT * 2.0 * seconds)


func steer(wanted: Vector2, seconds: float) -> void:
	var is_rowing: bool = wanted.length() > 0.1 and is_afloat()
	var aside: float = angle_difference(rotation.y, atan2(wanted.x, wanted.y)) if is_rowing else 0.0
	if stroke.advance(is_rowing, seconds):
		stroked.emit()
		for oar: Oar in _oars:
			rippled.emit(oar.blade())
	_pull_the_oars(clampf(aside / HARD_TURN, -1.0, 1.0), seconds)
	_turning = lerpf(_turning, clampf(aside / HARD_TURN, -1.0, 1.0) * TURNS_AT * (0.55 + stroke.power()), minf(1.0, TURN_EASE * seconds))
	speed += (stroke.power() * THRUST * maxf(0.0, cos(aside)) - speed * DRAG) * seconds
	_glide(seconds)
	_leave_a_wake(seconds)


func _wanted_way() -> Vector2:
	var camera: Camera3D = get_viewport().get_camera_3d()
	var pushed: Vector3 = Postman.screen_to_ground(Postman.input_vector(), camera.global_basis if camera != null else Basis.IDENTITY)
	return Vector2(pushed.x, pushed.z)


func _pull_the_oars(turn: float, seconds: float) -> void:
	for i: int in _oars.size():
		var wanted: float = clampf(1.0 - _oars[i].side * turn * (1.0 - OAR_THAT_BACKS), OAR_THAT_BACKS, 1.0)
		_strengths[i] = move_toward(_strengths[i], wanted, 2.0 * seconds)
		_oars[i].follow(stroke, _strengths[i])


func _glide(seconds: float) -> void:
	var before: Transform3D = transform
	var ahead: Vector2 = Vector2(sin(rotation.y), cos(rotation.y)) * speed * seconds
	rotation.y += _turning * seconds
	for way: Vector2 in [ahead, Vector2(ahead.x, 0.0), Vector2(0.0, ahead.y)]:
		if _is_clear(_spot() + way):
			position += Vector3(way.x, 0.0, way.y)
			if way != ahead:
				speed *= 1.0 - minf(1.0, 3.0 * seconds)
			return
	speed = 0.0
	var pushed_off: Vector2 = _way_off(_spot()) * PUSHED_OFF_AT * seconds
	if is_afloat() and stroke.effort > 0.0:
		position += Vector3(pushed_off.x, 0.0, pushed_off.y)
	else:
		transform = before


func _leave_a_wake(seconds: float) -> void:
	_next_wake -= seconds * clampf(speed, 0.0, 1.5)
	if _next_wake <= 0.0:
		_next_wake = WAKE_EVERY
		rippled.emit(to_global(Vector3(0.0, DRAUGHT, -LENGTH * 0.5)))


func _carry_the_rower() -> void:
	rower.global_position = to_global(STANDS)
	rower.character().face_at_once(-global_basis.z)
	_place_the_body()


func _place_the_body() -> void:
	var strength: float = clampf((_strengths[0] + _strengths[1]) * 0.5, 0.25, 1.0) * stroke.effort
	_body.lean = lerpf(SITS_UPRIGHT, lerpf(REACHES_FORWARD, LEANS_BACK, stroke.pulled()), strength)
	_body.glance = LOOKS_OVER_THE_SHOULDER * smoothstep(0.55, 0.9, sin(TAU * _time / LOOKS_EVERY)) * stroke.effort
	_body.hips = to_global(HIPS)
	for side: String in RowingBody.SIDES:
		var hand: float = -RowingBody.SIDES[side]
		_body.feet[side] = to_global(FOOT * Vector3(hand, 1.0, 1.0))
		_body.grips[side] = _oars[0 if hand < 0.0 else 1].grip()


func _change_seat(seated: float) -> void:
	var sitting: Tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	sitting.tween_method(_sit_down_by, 1.0 - seated, seated, SIT_SECONDS).set_trans(Tween.TRANS_SINE)
	await sitting.finished


func _sit_down_by(share: float) -> void:
	rower.global_position = to_global(STANDS)
	_body.share = share
	_place_the_body()


func _step_across(from: Vector3, landing_spot: Callable) -> void:
	rower.character().face((landing_spot.call() as Vector3) - from)
	rower.character().lean_by(Vector2.ZERO)
	rower.character().take_pose(&"walk", 1.1)
	var step: Tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	step.tween_method(func(share: float) -> void:
		rower.global_position = from.lerp(landing_spot.call() as Vector3, share) + Vector3.UP * sin(PI * share) * STEP_HEIGHT, 0.0, 1.0, STEP_SECONDS)
	await step.finished


func _take_the_weight(push: float) -> void:
	_roll_speed += push * WEIGHT
	rippled.emit(to_global(Vector3(0.0, DRAUGHT, 0.0)))


func _settle(delta: float) -> void:
	var bed: float = MillRelief.height_at(_spot())
	position.y = maxf(bed + 0.05, works.pond_level - DRAUGHT)
	var rocking: float = 1.0 if is_afloat() else 0.0
	_roll_speed += (-_roll * SPRING - _roll_speed * DAMPING) * delta
	_roll += _roll_speed * delta
	rotation.z = LEANS_LEFT * (0.0 if is_boarded() else (1.0 if is_afloat() else 2.6)) + (sin(_time * 1.1) * 0.02 + _roll) * rocking
	rotation.x = (sin(_time * 0.8 + 1.0) * 0.015 - stroke.power() * 0.02) * rocking


func _spot() -> Vector2:
	return Vector2(position.x, position.z)


func _is_clear(spot: Vector2) -> bool:
	return _way_off(spot) == Vector2.ZERO


func _way_off(spot: Vector2) -> Vector2:
	var away: Vector2 = Vector2.ZERO
	var keel: Vector2 = Vector2(sin(rotation.y), cos(rotation.y))
	for along: float in HULL_ENDS:
		var part: Vector2 = spot + keel * along
		var room: float = BEAM * 0.5 * (1.0 - TAPERS_BY * absf(along) / HULL_ENDS[-1]) + CLEAR_OF_THE_JETTY
		if _nearness(part, room) > 0.0:
			away -= Vector2(_nearness(part + Vector2(0.1, 0.0), room) - _nearness(part - Vector2(0.1, 0.0), room), _nearness(part + Vector2(0.0, 0.1), room) - _nearness(part - Vector2(0.0, 0.1), room))
	return away.normalized()


static func _nearness(spot: Vector2, room: float) -> float:
	return maxf(MillPlan.distance_to_pond(spot) - CLEAR_OF_THE_BANK, maxf(CLEAR_OF_THE_ISLAND - MillPlan.distance_to_island(spot), room - MillPlan.distance_to_footbridge(spot)))


static func _hull() -> MeshInstance3D:
	var skin: SurfaceTool = SurfaceTool.new()
	skin.begin(Mesh.PRIMITIVE_TRIANGLES)
	for shell: float in [1.0, 0.9]:
		for rib: int in RIBS:
			for side: int in 8:
				for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)] if shell == 1.0 \
						else [Vector2i(0, 0), Vector2i(1, 1), Vector2i(1, 0), Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1)]:
					skin.add_vertex(_on_the_hull(float(rib + corner.y) / RIBS, float(side + corner.x) / 8.0, shell))
	skin.generate_normals()
	var paint: ShaderMaterial = PaintedFace.material(PaintedFace.WALL, Joinery.WOOD, 1.2)
	paint.set_shader_parameter(&"painted_on_the_model", true)
	paint.set_shader_parameter(&"tint", Color(0.62, 0.86, 0.95))
	skin.set_material(paint)
	var hull: MeshInstance3D = MeshInstance3D.new()
	hull.name = "Hull"
	hull.mesh = skin.commit()
	return hull


static func _floor() -> MeshInstance3D:
	var planks: Joinery = Joinery.of(Joinery.WOOD, Joinery.OAK)
	for i: int in FLOOR_PLANKS:
		var along: float = lerpf(0.05, 0.95, (float(i) + 0.5) / FLOOR_PLANKS)
		var edge: Vector3 = _on_the_hull(along, 0.74, 0.86)
		planks.board(Vector3(edge.x * 2.0, 0.03, LENGTH * 0.9 / FLOOR_PLANKS * 0.97), Vector3(0.0, FLOOR, edge.z))
	return planks.built("Floor")


static func _on_the_hull(along: float, around: float, shell: float) -> Vector3:
	var from_the_middle: float = absf(along * 2.0 - 1.0)
	var half: float = BEAM * 0.5 * sqrt(maxf(1.0 - pow(from_the_middle, 2.6), 0.0)) * shell
	var turn: float = PI * (around - 0.5)
	var rise: float = DEPTH + 0.16 * from_the_middle * from_the_middle
	var keel: float = 0.1 * pow(from_the_middle, 3.0) + (1.0 - shell) * 0.4
	return Vector3(sin(turn) * half, lerpf(rise, keel, pow(cos(turn), 0.6)), (along - 0.5) * LENGTH)
