class_name BrookFish
extends Node3D

const COUNT: int = 9
const LIKES_DEEPER_THAN: float = 0.36
const BARELY_SWIMS_IN: float = 0.1
const DEEP_CELLS_EACH: int = 7
const LOOKS_AROUND: float = 2.2
const SPEED: float = 0.55
const HURRIES: float = 1.5
const LONG: float = 0.34
const COLORS: Array[Color] = [Color(0.95, 0.55, 0.28), Color(0.42, 0.48, 0.56), Color(0.95, 0.78, 0.45)]
const FRIGHTENED_WITHIN: float = 1.3

var ground: MovingGround
var postman: Postman
var fish: Array[Node3D] = []

var _wants: Array[Vector2] = []
var _home: Vector2
var _chance: RandomNumberGenerator = RandomNumberGenerator.new()
var _welcome: int = 0
var _counts_again_in: float = 0.0


static func of(moving: MovingGround, walker: Postman) -> BrookFish:
	var shoal: BrookFish = BrookFish.new()
	shoal.name = "Fish"
	shoal.ground = moving
	shoal.postman = walker
	return shoal


func _ready() -> void:
	_home = BrookPlan.brook[0].lerp(BrookPlan.brook[1], 0.5)
	for where: Vector2 in BrookPlan.brook:
		if where.y > BrookPlan.ground().position.y + 1.2:
			_home = where
			break
	for i: int in COUNT:
		var one: Node3D = _shaped(COLORS[i % COLORS.size()])
		one.position = Vector3(_home.x, 0.0, _home.y)
		one.visible = false
		add_child(one)
		fish.append(one)
		_wants.append(_home)


func _process(delta: float) -> void:
	_counts_again_in -= delta
	if _counts_again_in <= 0.0:
		_counts_again_in = 1.0
		_welcome = mini(COUNT, _deep_cells() / DEEP_CELLS_EACH)
	for i: int in COUNT:
		_swim(i, delta)


func swimming() -> int:
	return fish.filter(func(one: Node3D) -> bool: return one.visible).size()


func _swim(i: int, delta: float) -> void:
	var one: Node3D = fish[i]
	var here: Vector2 = Vector2(one.position.x, one.position.z)
	var stays: bool = i < _welcome
	if not one.visible:
		one.visible = stays
		return
	if not stays and here.distance_to(_home) < 0.4:
		one.visible = false
		return
	var is_frightened: bool = here.distance_to(Vector2(postman.global_position.x, postman.global_position.z)) < FRIGHTENED_WITHIN
	if here.distance_to(_wants[i]) < 0.2 or is_frightened and _chance.randf() < 0.1 or not _can_cross(here, _wants[i]):
		_wants[i] = _home if not stays else _a_better_place(here, is_frightened)
	var way: Vector2 = here.direction_to(_wants[i])
	here += way * minf(SPEED * (HURRIES if is_frightened else 1.0) * delta, here.distance_to(_wants[i]))
	var deep: float = ground.depth_at(here)
	one.position = Vector3(here.x, ground.height_at(here) + clampf(deep * 0.55, 0.05, 0.6), here.y)
	if way != Vector2.ZERO:
		one.rotation.y = lerp_angle(one.rotation.y, atan2(way.x, way.y), 1.0 - exp(-5.0 * delta))
	(one.get_node(^"Tail") as Node3D).rotation.y = sin(Time.get_ticks_msec() * 0.009 + i * 2.0) * 0.5


func _a_better_place(here: Vector2, is_frightened: bool) -> Vector2:
	var best: Vector2 = here
	var best_worth: float = -INF
	var threat: Vector2 = Vector2(postman.global_position.x, postman.global_position.z)
	for attempt: int in 10:
		var there: Vector2 = here + Vector2.from_angle(_chance.randf() * TAU) * _chance.randf_range(0.5, LOOKS_AROUND)
		if not BrookPlan.ground().grow(-0.9).has_point(there) or not _can_cross(here, there):
			continue
		var worth: float = minf(ground.depth_at(there), 0.6) * 2.0 - ground.current_at(there).length() * 0.3 + _chance.randf() * 0.5 + (there.distance_to(threat) if is_frightened else 0.0)
		if worth > best_worth:
			best = there
			best_worth = worth
	return best


func _can_cross(from: Vector2, to: Vector2) -> bool:
	for share: float in [0.34, 0.67, 1.0]:
		if ground.depth_at(from.lerp(to, share)) < BARELY_SWIMS_IN:
			return false
	return true


func _deep_cells() -> int:
	var deep: int = 0
	for index: int in ground.water.depth.size():
		if ground.water.depth[index] > LIKES_DEEPER_THAN and BrookPlan.middle_of(index % ground.water.columns, index / ground.water.columns).distance_to(BrookPlan.pond) > 3.2:
			deep += 1
	return deep


static func _shaped(color: Color) -> Node3D:
	var one: Node3D = Node3D.new()
	var body: SphereMesh = SphereMesh.new()
	body.radius = LONG * 0.5
	body.height = LONG
	body.radial_segments = 12
	body.rings = 6
	one.add_child(Joinery.of(Joinery.PLASTER, color).piece(body, Transform3D(Basis.from_scale(Vector3(0.36, 0.42, 1.0)), Vector3.ZERO)).built("Body"))
	var tail: Node3D = Node3D.new()
	tail.name = "Tail"
	tail.position.z = -LONG * 0.42
	var fin: PrismMesh = PrismMesh.new()
	fin.size = Vector3(0.16, 0.17, 0.02)
	tail.add_child(Joinery.of(Joinery.PLASTER, color.lightened(0.2)).piece(fin, Transform3D(Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.BACK, PI * 0.5), Vector3(0.0, 0.0, -0.05))).built("Fin"))
	one.add_child(tail)
	return one
