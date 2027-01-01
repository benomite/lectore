class_name OldSaw
extends Node3D

signal cut
signal sawn

const TALL: float = 2.3
const BENCH: float = 0.62
const BLADE_LOW: float = 0.5
const BLADE_LONG: float = 1.15
const STROKES_A_LOG: float = 9.0
const STARTS_AT: float = -0.95
const ENDS_AT: float = 0.95
const FOOT: float = -0.5
const MOST_PLANKS: int = 6
const PLANKS_A_LOG: int = 2
const ADVANCES: float = 0.35

var hook: RopeHook
var log_on_it: Timber
var planks: Array[Timber] = []
var strokes: float = 0.0

var _blade: Node3D = Node3D.new()
var _dust: CPUParticles3D
var _was_pulled: float = 0.0


static func standing(at: Vector3, turned: float) -> OldSaw:
	var saw: OldSaw = OldSaw.new()
	saw.name = "OldSaw"
	saw.position = at
	saw.rotation.y = turned
	return saw


func _ready() -> void:
	var wood: Joinery = Joinery.of(Joinery.WOOD, Joinery.DARK_OAK)
	for side: float in [-0.5, 0.5]:
		wood.beam(Vector3(0.0, FOOT, side), Vector3(0.0, TALL, side), 0.13)
	wood.beam(Vector3(0.0, TALL, -0.65), Vector3(0.0, TALL, 0.65), 0.14)
	for side: float in [-0.2, 0.2]:
		wood.beam(Vector3(-1.75, BENCH, side), Vector3(1.9, BENCH, side), 0.09)
		for along: float in [-1.5, 1.6]:
			wood.beam(Vector3(along, FOOT, side * 1.5), Vector3(along, BENCH, side), 0.08)
	wood.pole(Vector3(0.0, TALL + 0.12, -0.09), Vector3(0.0, TALL + 0.12, 0.09), 0.1)
	add_child(wood.built("Frame"))
	_blade.add_child(Joinery.of(Joinery.WOOD, Joinery.PALE_WOOD).beam(Vector3(0.0, 0.0, -0.42), Vector3(0.0, 0.0, 0.42), 0.08).beam(Vector3(0.0, BLADE_LONG, -0.42), Vector3(0.0, BLADE_LONG, 0.42), 0.08) \
			.beam(Vector3(0.0, 0.0, -0.4), Vector3(0.0, BLADE_LONG, -0.4), 0.06).beam(Vector3(0.0, 0.0, 0.4), Vector3(0.0, BLADE_LONG, 0.4), 0.06).built("Sash"))
	_blade.add_child(_toothed_blade())
	_blade.position.y = BLADE_LOW - 0.28
	add_child(_blade)
	_sawdust()
	Solids.furniture(self, [Solids.box(Vector3(3.6, 1.0, 0.5)), _post_at(-0.5), _post_at(0.5)])
	hook = RopeHook.on(self, AtHand.flat(to_global(Vector3(0.0, 0.0, 0.9))), to_global(Vector3(0.0, TALL + 0.22, 0.0)), func() -> Vector3: return _blade.to_global(Vector3.UP * BLADE_LONG), _pull)


func offers_to(hand: BrookHand, ahead: Vector2) -> Array[AtHand]:
	if hand.held != null:
		if hand.held is Timber and (hand.held as Timber).is_log and log_on_it == null and planks.size() + PLANKS_A_LOG <= MOST_PLANKS:
			return [AtHand.of(self, _gap_to(ahead), hand.hand_over.bind(global_transform * _log_rests_at(), _receive))]
	elif hand.is_free() and not planks.is_empty():
		var plank: Timber = planks.back()
		return [AtHand.of(plank, AtHand.flat(plank.global_position).distance_to(ahead) * 0.6, _give_a_plank_to.bind(hand))]
	return []


func _receive(timber: BrookPiece) -> void:
	timber.reparent(self)
	log_on_it = timber as Timber
	strokes = 0.0


func _give_a_plank_to(hand: BrookHand) -> void:
	var plank: Timber = planks.pop_back()
	hand.take(plank)


func _process(delta: float) -> void:
	if log_on_it != null:
		log_on_it.transform = log_on_it.transform.interpolate_with(_log_rests_at(), minf(1.0, delta / ADVANCES))


func _pull(pulled: float) -> void:
	_blade.position.y = BLADE_LOW - 0.28 + clampf(pulled, 0.0, 0.84) * 0.75
	if pulled < 0.3 and _was_pulled >= 0.3:
		_bite()
	_was_pulled = pulled


func _bite() -> void:
	if log_on_it == null:
		return
	strokes += 1.0
	_dust.restart()
	cut.emit()
	if strokes >= STROKES_A_LOG:
		log_on_it.queue_free()
		log_on_it = null
		for i: int in PLANKS_A_LOG:
			_stack_a_plank()
		sawn.emit()


func _stack_a_plank() -> void:
	var plank: Timber = Timber.sawn_plank()
	plank.is_held = true
	plank.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(ENDS_AT, BENCH + 0.08 + planks.size() * 0.065, 0.0))
	add_child(plank)
	planks.append(plank)


func _log_rests_at() -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(lerpf(STARTS_AT, ENDS_AT, strokes / STROKES_A_LOG), BENCH + 0.045 + Timber.LOG_RADIUS + planks.size() * 0.065, 0.0))


func _gap_to(ahead: Vector2) -> float:
	var ends: Array[Vector2] = [AtHand.flat(to_global(Vector3.LEFT * 1.6)), AtHand.flat(to_global(Vector3.RIGHT * 1.6))]
	return Geometry2D.get_closest_point_to_segment(ahead, ends[0], ends[1]).distance_to(ahead) * 0.6


func _toothed_blade() -> MeshInstance3D:
	var iron: Joinery = Joinery.of(Joinery.PLASTER, Color(0.66, 0.68, 0.74)).board(Vector3(0.12, BLADE_LONG, 0.014), Vector3(0.0, BLADE_LONG * 0.5, 0.0))
	for i: int in 14:
		iron.board(Vector3(0.05, 0.05, 0.014), Vector3(-0.06, 0.08 + i * BLADE_LONG / 15.0, 0.0), Vector3(0.0, 0.0, PI * 0.25))
	return iron.built("Blade")


func _sawdust() -> void:
	_dust = CPUParticles3D.new()
	_dust.one_shot = true
	_dust.emitting = false
	_dust.amount = 18
	_dust.lifetime = 0.9
	_dust.explosiveness = 0.7
	_dust.direction = Vector3(-0.5, -0.3, 0.0)
	_dust.spread = 50.0
	_dust.initial_velocity_max = 0.9
	var grain: BoxMesh = BoxMesh.new()
	grain.size = Vector3.ONE * 0.025
	grain.material = FlatPaint.of(Joinery.PALE_WOOD)
	_dust.mesh = grain
	_dust.position = Vector3(-0.05, BENCH + 0.15, 0.0)
	add_child(_dust)


func _post_at(side: float) -> CollisionShape3D:
	var post: CollisionShape3D = Solids.post(0.12)
	post.position.z = side
	return post
