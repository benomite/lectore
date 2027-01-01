class_name DriftingLeaves
extends Node3D

const COUNT: int = 18
const FLOATS_IN: float = 0.03
const WAITS: float = 16.0
const OUT_OF_SIGHT: float = 7.0
const COLORS: Array[Color] = [Color(0.93, 0.66, 0.3), Color(0.72, 0.76, 0.36), Color(0.88, 0.48, 0.3)]

var ground: MovingGround
var postman: Postman

var _leaves: Array[MeshInstance3D] = []
var _stranded: PackedFloat32Array = PackedFloat32Array()
var _chance: RandomNumberGenerator = RandomNumberGenerator.new()


static func of(moving: MovingGround, walker: Postman) -> DriftingLeaves:
	var leaves: DriftingLeaves = DriftingLeaves.new()
	leaves.name = "Leaves"
	leaves.ground = moving
	leaves.postman = walker
	return leaves


func _ready() -> void:
	_chance.seed = 5
	_stranded.resize(COUNT)
	for i: int in COUNT:
		var leaf: MeshInstance3D = MeshInstance3D.new()
		var blade: SphereMesh = SphereMesh.new()
		blade.radius = 0.09
		blade.height = 0.02
		blade.radial_segments = 10
		blade.rings = 3
		blade.material = FlatPaint.of(COLORS[i % COLORS.size()])
		leaf.mesh = blade
		leaf.scale = Vector3(0.6, 1.0, 1.0)
		add_child(leaf)
		_leaves.append(leaf)
		_drop_upstream(leaf, float(i) / COUNT)


func _process(delta: float) -> void:
	for i: int in COUNT:
		var leaf: MeshInstance3D = _leaves[i]
		var here: Vector2 = Vector2(leaf.position.x, leaf.position.z)
		var current: Vector2 = ground.current_at(here)
		var next: Vector2 = here + current * delta
		if ground.depth_at(next) > FLOATS_IN:
			here = next
			leaf.rotation.y += current.x * delta * 0.8
		_stranded[i] = 0.0 if current.length() > 0.08 else _stranded[i] + delta
		leaf.position = Vector3(here.x, ground.height_at(here) + ground.depth_at(here) + 0.012, here.y)
		var is_gone: bool = not BrookPlan.ground().grow(-0.8).has_point(here)
		if is_gone or _stranded[i] > WAITS and leaf.position.distance_to(postman.global_position) > OUT_OF_SIGHT:
			_drop_upstream(leaf, _chance.randf() * 0.1)
			_stranded[i] = 0.0


func _drop_upstream(leaf: MeshInstance3D, share: float) -> void:
	var along: int = clampi(roundi(share * BrookPlan.brook.size()), 0, BrookPlan.brook.size() - 1)
	while BrookPlan.brook[along].y < BrookPlan.ground().position.y + 1.3:
		along += 1
	var spot: Vector2 = BrookPlan.brook[along] + Vector2(_chance.randf_range(-0.45, 0.45), 0.0)
	leaf.position = Vector3(spot.x, 0.0, spot.y)
