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
const FASTEST: float = 1.9
const PUSH: float = 0.9
const DRAG: float = 0.55
const TURN_RATE: float = 1.5
const CLEAR_OF_THE_BANK: float = -1.1
const CLEAR_OF_THE_ISLAND: float = 1.35
const SEAT: Vector3 = Vector3(0.0, -0.12, -0.25)
const STROKE_EVERY: float = 1.5
const REACH_OF_A_STEP: float = 2.6
const CLEAR_OF_THE_HULL: Array[float] = [1.7, 2.1, 2.6]

signal stroked

var works: MillWorks
var rower: Postman
var velocity: Vector2 = Vector2.ZERO

var _body: StaticBody3D
var _oars: Array[Node3D] = []
var _time: float = 0.0
var _rowing: float = 0.0


func _init(mill_works: MillWorks) -> void:
	works = mill_works


func _ready() -> void:
	add_child(_hull())
	add_child(_floor())
	add_child(Joinery.of(Joinery.WOOD, Joinery.PALE_WOOD).board(Vector3(BEAM * 0.86, 0.05, 0.3), Vector3(0.0, 0.26, -0.25)) \
			.board(Vector3(BEAM * 0.6, 0.05, 0.26), Vector3(0.0, 0.26, 0.75)).built("Benches"))
	for side: float in [-1.0, 1.0]:
		var oar: Node3D = Node3D.new()
		oar.position = Vector3(side * BEAM * 0.47, DEPTH + 0.05, 0.05)
		oar.add_child(Joinery.of(Joinery.WOOD, Joinery.OAK).pole(Vector3(-side * 0.35, 0.12, 0.0), Vector3(side * 1.1, -0.42, 0.0), 0.028) \
				.board(Vector3(0.42, 0.03, 0.16), Vector3(side * 1.2, -0.47, 0.0), Vector3(0.0, 0.0, -side * 0.36)).built("Oar"))
		add_child(oar)
		_oars.append(oar)
	_body = Solids.furniture(self, [Solids.box(Vector3(BEAM * 0.8, 1.2, LENGTH * 0.85))])
	_settle(0.0)


func _physics_process(delta: float) -> void:
	_time += delta
	_body.collision_layer = 0 if is_boarded() else Solids.FURNITURE
	if is_boarded():
		_row(delta)
	_settle(delta)


func is_afloat() -> bool:
	return works.pond_level > FLOATS_FROM


func is_boarded() -> bool:
	return rower != null


func board(postman: Postman) -> void:
	rower = postman
	rower.controlled = false
	rower.walk_direction = Vector3.ZERO
	rower.sit_on(_seat())


func leave() -> void:
	var ashore: Vector2 = landing()
	rower.stand_up()
	rower.controlled = true
	rower.global_position = MillRelief.on_walkway(Vector3(ashore.x, 0.0, ashore.y))
	rower = null
	velocity = Vector2.ZERO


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


func steer(wanted: Vector2, seconds: float) -> void:
	velocity = velocity.move_toward(wanted * FASTEST if is_afloat() else Vector2.ZERO, (PUSH if wanted != Vector2.ZERO else DRAG) * seconds)
	var next: Vector2 = _spot() + velocity * seconds
	if _is_open_water(next):
		position.x = next.x
		position.z = next.y
	else:
		velocity = velocity.bounce((_spot() - next).normalized()) * 0.3 if velocity != Vector2.ZERO else velocity
	if velocity.length() > 0.15:
		rotation.y = lerp_angle(rotation.y, atan2(velocity.x, velocity.y), minf(1.0, TURN_RATE * seconds))


func _row(delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	var pushed: Vector3 = Postman.screen_to_ground(Postman.input_vector(), camera.global_basis if camera != null else Basis.IDENTITY)
	steer(Vector2(pushed.x, pushed.z), delta)
	if pushed != Vector3.ZERO and is_afloat():
		var before: float = _rowing
		_rowing = fmod(_rowing + delta, STROKE_EVERY)
		if _rowing < before:
			stroked.emit()
	for i: int in _oars.size():
		var phase: float = TAU * _rowing / STROKE_EVERY
		_oars[i].rotation = Vector3(0.0, sin(phase) * 0.45 * (1.0 if i == 0 else -1.0), cos(phase) * 0.12 * (1.0 if i == 0 else -1.0))
	var seat: Transform3D = _seat()
	rower.global_position = seat.origin
	rower.character().face_at_once(seat.basis.z)


func _seat() -> Transform3D:
	return global_transform * Transform3D(Basis.IDENTITY, SEAT)


func _settle(_delta: float) -> void:
	var bed: float = MillRelief.height_at(_spot())
	position.y = maxf(bed + 0.05, works.pond_level - DRAUGHT)
	var rocking: float = 1.0 if is_afloat() else 0.0
	rotation.z = LEANS_LEFT * (1.0 if is_afloat() else 2.6) + sin(_time * 1.1) * 0.02 * rocking
	rotation.x = sin(_time * 0.8 + 1.0) * 0.015 * rocking


func _spot() -> Vector2:
	return Vector2(position.x, position.z)


static func _is_open_water(spot: Vector2) -> bool:
	return MillPlan.distance_to_pond(spot) < CLEAR_OF_THE_BANK and MillPlan.distance_to_island(spot) > CLEAR_OF_THE_ISLAND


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
		var edge: Vector3 = _on_the_hull(along, 0.8, 0.9)
		planks.board(Vector3(edge.x * 2.0, 0.03, LENGTH * 0.9 / FLOOR_PLANKS * 0.97), Vector3(0.0, FLOOR, edge.z))
	return planks.built("Floor")


static func _on_the_hull(along: float, around: float, shell: float) -> Vector3:
	var from_the_middle: float = absf(along * 2.0 - 1.0)
	var half: float = BEAM * 0.5 * sqrt(maxf(1.0 - pow(from_the_middle, 2.6), 0.0)) * shell
	var turn: float = PI * (around - 0.5)
	var rise: float = DEPTH + 0.16 * from_the_middle * from_the_middle
	var keel: float = 0.1 * pow(from_the_middle, 3.0) + (1.0 - shell) * 0.4
	return Vector3(sin(turn) * half, lerpf(rise, keel, pow(cos(turn), 0.6)), (along - 0.5) * LENGTH)
