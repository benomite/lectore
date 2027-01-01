class_name PulledBell
extends Node3D

signal rang

const RING_HEIGHT: float = 1.5
const HEAVY: float = 0.15
const TALL: float = 2.75
const SWINGS_BY: float = 0.75
const STRIKES_AT: float = 0.8
const BACK_BELOW: float = 0.4
const SETTLES: float = 2.2
const BRONZE: Color = Color(0.93, 0.72, 0.36)

var point: PullPoint

var _bell: Node3D = Node3D.new()
var _rope: RopeLine = RopeLine.new()
var _may_strike: bool = true
var _push: float = 0.0


static func at(where: Vector2) -> PulledBell:
	var bell: PulledBell = PulledBell.new()
	bell.name = "PulledBell"
	bell.position = YardPlan.on_ground(where)
	bell.point = PullPoint.at(where, RING_HEIGHT, HEAVY)
	return bell


func _ready() -> void:
	var wood: Joinery = Joinery.of(Joinery.WOOD, Joinery.DARK_OAK)
	for side: float in [-0.75, 0.75]:
		wood.beam(Vector3(side, -0.1, -0.7), Vector3(side, TALL, -0.7), 0.16)
		wood.beam(Vector3(side, TALL - 0.7, -0.7), Vector3(side * 0.35, TALL, -0.7), 0.09)
	wood.beam(Vector3(-1.0, TALL, -0.7), Vector3(1.0, TALL, -0.7), 0.17)
	add_child(wood.built("Frame"))
	_bell.position = Vector3(0.0, TALL - 0.12, -0.7)
	add_child(_bell)
	_bell.add_child(Joinery.of(Joinery.PLASTER, BRONZE).pole(Vector3(0.0, -0.72, 0.0), Vector3(0.0, -0.62, 0.0), 0.38, 0.33) \
			.pole(Vector3(0.0, -0.62, 0.0), Vector3(0.0, -0.3, 0.0), 0.33, 0.22).pole(Vector3(0.0, -0.3, 0.0), Vector3(0.0, -0.14, 0.0), 0.22, 0.1).pole(Vector3(0.0, -0.14, 0.0), Vector3(0.0, 0.04, 0.0), 0.05).built("Bronze"))
	_bell.add_child(Joinery.of(Joinery.PLASTER, Joinery.IRON).pole(Vector3(0.0, -0.84, 0.0), Vector3(0.0, -0.7, 0.0), 0.07).built("Clapper"))
	_bell.add_child(Joinery.of(Joinery.WOOD, Joinery.OAK).beam(Vector3.ZERO, Vector3(0.0, 0.0, 0.7), 0.07).built("Lever"))
	add_child(_rope)
	var ring: TorusMesh = TorusMesh.new()
	ring.inner_radius = 0.07
	ring.outer_radius = 0.1
	var iron: MeshInstance3D = Joinery.of(Joinery.PLASTER, Color(0.9, 0.3, 0.22)).piece(ring, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO)).built("Ring")
	_rope.add_child(iron)
	var posts: Array[CollisionShape3D] = []
	for side: float in [-0.75, 0.75]:
		var post: CollisionShape3D = Solids.post(0.14)
		post.position += Vector3(side, 0.0, -0.7)
		posts.append(post)
	Solids.furniture(self, posts)


func _process(delta: float) -> void:
	_push = move_toward(_push, 0.0, delta * SETTLES)
	var pull: float = maxf(point.pulled, sin(_push * PI))
	_bell.rotation.x = pull * SWINGS_BY
	var ring: Vector3 = Vector3(0.0, RING_HEIGHT - 0.3 * pull, 0.0)
	_rope.stretch([[_bell.transform * Vector3(0.0, 0.0, 0.68), ring + Vector3.UP * 0.09]])
	(_rope.get_node("Ring") as Node3D).position = ring
	if pull > STRIKES_AT and _may_strike:
		rang.emit()
	_may_strike = pull < BACK_BELOW if not _may_strike else pull <= STRIKES_AT


func pull_by_hand() -> void:
	_push = 1.0
