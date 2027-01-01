class_name ThirstyFlowers
extends Node3D

const COUNT: int = 150
const FARTHEST_FROM_WATER: float = 1.25
const GROWS_IN: float = 14.0
const WITHERS_IN: float = 60.0
const DRINKS: float = 0.02
const LOOKS_AT_ONCE: int = 20

var ground: MovingGround

var _groups: Array[PaintedGroup] = []
var _drinks_at: Array[PackedVector2Array] = []
var _grown: Array[PackedFloat32Array] = []
var _next: int = 0
var _round_took: float = 0.0
var _last_round: float = 1.0


static func along(moving: MovingGround) -> ThirstyFlowers:
	var flowers: ThirstyFlowers = ThirstyFlowers.new()
	flowers.name = "ThirstyFlowers"
	flowers.ground = moving
	return flowers


func _ready() -> void:
	var chance: RandomNumberGenerator = RandomNumberGenerator.new()
	chance.seed = 12
	for planting: Array in [[VillageGarden.POPPIES, 0.55], [VillageGarden.WHEAT, 0.85]]:
		var stands: Array[Vector3] = []
		var mouths: PackedVector2Array = PackedVector2Array()
		while stands.size() < COUNT:
			var line: PackedVector2Array = BrookPlan.old_bed if chance.randf() < 0.65 else BrookPlan.brook
			var mouth: Vector2 = line[chance.randi_range(0, line.size() - 1)]
			var spot: Vector2 = mouth + Vector2.from_angle(chance.randf() * TAU) * chance.randf_range(0.8, FARTHEST_FROM_WATER + 0.7)
			if BrookPlan.ground().grow(-1.5).has_point(spot) and minf(BrookPlan.distance_to_water(spot), BrookPlan.distance_to_old_bed(spot)) > 0.25:
				stands.append(Vector3(spot.x, ground.height_at(spot), spot.y))
				mouths.append(mouth)
		var group: PaintedGroup = PaintedGroup.tufts(planting[0], planting[1], stands, 0.07, chance)
		add_child(group)
		_groups.append(group)
		_drinks_at.append(mouths)
		var grown: PackedFloat32Array = PackedFloat32Array()
		grown.resize(COUNT)
		_grown.append(grown)
	for kind: int in _groups.size():
		for i: int in COUNT:
			_grown[kind][i] = 1.0 if _can_drink(kind, i) else 0.0
			_groups[kind].grow_to(i, _grown[kind][i])


func _process(delta: float) -> void:
	_round_took += delta
	for i: int in LOOKS_AT_ONCE:
		var kind: int = _next / COUNT
		_live(kind, _next % COUNT)
		_next = (_next + 1) % (_groups.size() * COUNT)
		if _next == 0:
			_last_round = _round_took
			_round_took = 0.0


func grown_near(spot: Vector2, reach: float) -> float:
	var all: float = 0.0
	for kind: int in _groups.size():
		for i: int in COUNT:
			if _drinks_at[kind][i].distance_to(spot) < reach:
				all += _grown[kind][i]
	return all


func _live(kind: int, i: int) -> void:
	var before: float = _grown[kind][i]
	_grown[kind][i] = move_toward(before, 1.0, _last_round / GROWS_IN) if _can_drink(kind, i) else move_toward(before, 0.0, _last_round / WITHERS_IN)
	if _grown[kind][i] != before:
		_groups[kind].grow_to(i, smoothstep(0.0, 1.0, _grown[kind][i]))


func _can_drink(kind: int, i: int) -> bool:
	return ground.depth_at(_drinks_at[kind][i]) > DRINKS
