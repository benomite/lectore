class_name OldBell
extends Node3D

signal struck

const TALL: float = 2.5
const SWINGS: float = 0.85
const BRONZE: Color = Color(0.93, 0.72, 0.36)
const FOOT: float = -0.5
const LEVER: Vector3 = Vector3(0.0, 0.34, 0.0)

var hook: RopeHook

var _bell: Node3D = Node3D.new()
var _was_pulled: float = 0.0


static func standing(at: Vector3, toward: Vector3) -> OldBell:
	var bell: OldBell = OldBell.new()
	bell.name = "OldBell"
	bell.position = at
	bell.rotation.y = atan2(toward.x - at.x, toward.z - at.z)
	return bell


func _ready() -> void:
	var wood: Joinery = Joinery.of(Joinery.WOOD, Joinery.DARK_OAK)
	for side: float in [-0.6, 0.6]:
		wood.beam(Vector3(side, FOOT, 0.0), Vector3(side, TALL + 0.1, 0.0), 0.14)
	wood.beam(Vector3(-0.8, TALL + 0.1, 0.0), Vector3(0.8, TALL + 0.1, 0.0), 0.15)
	add_child(wood.built("Frame"))
	_bell.position = Vector3(0.0, TALL, 0.0)
	add_child(_bell)
	_bell.add_child(Joinery.of(Joinery.PLASTER, BRONZE).pole(Vector3.DOWN * 0.66, Vector3.DOWN * 0.58, 0.3, 0.26).pole(Vector3.DOWN * 0.58, Vector3.DOWN * 0.3, 0.26, 0.17) \
			.pole(Vector3.DOWN * 0.3, Vector3.DOWN * 0.16, 0.17, 0.08).pole(Vector3.DOWN * 0.16, Vector3.ZERO, 0.04).built("Bronze"))
	_bell.add_child(Joinery.of(Joinery.PLASTER, Joinery.IRON).pole(Vector3.DOWN * 0.76, Vector3.DOWN * 0.64, 0.06).pole(Vector3(0.0, 0.0, 0.12), LEVER + Vector3(0.0, 0.0, 0.12), 0.025).built("Iron"))
	Solids.furniture(self, [_post_at(-0.6), _post_at(0.6)])
	hook = RopeHook.on(self, AtHand.flat(global_position), _top_of_the_lever(), _top_of_the_lever, _swing)


func _top_of_the_lever() -> Vector3:
	return _bell.to_global(LEVER + Vector3(0.0, 0.0, 0.12))


func _swing(pulled: float) -> void:
	_bell.rotation.x = -pulled * SWINGS
	if pulled < 0.3 and _was_pulled >= 0.3:
		struck.emit()
	_was_pulled = pulled


func _post_at(across: float) -> CollisionShape3D:
	var post: CollisionShape3D = Solids.post(0.12)
	post.position.x = across
	return post
