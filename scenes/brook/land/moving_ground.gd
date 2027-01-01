class_name MovingGround
extends RefCounted

const SPADEFUL: float = 0.22
const SPADE_REACH: float = 0.62
const STONE_REACH: float = 0.5
const STONE_TALL: float = 0.34
const RESTS_ON_WITHIN: float = 0.3
const DEEPEST: float = 0.75
const HIGHEST: float = 1.1
const BROOK_DEPTH: float = 0.2

var water: FlowingWater
var bare: PackedFloat32Array = PackedFloat32Array()
var stones: Array[BrookStone] = []
var version: int = 0

var _earth: PackedFloat32Array
var _untouched: PackedFloat32Array
var _corner: Vector2 = BrookPlan.ground().position


func _init() -> void:
	water = FlowingWater.new(BrookPlan.columns, BrookPlan.rows, BrookPlan.cell, func(column: int, row: int) -> float: return BrookPlan.height_at(BrookPlan.middle_of(column, row)))
	_earth = water.bed.duplicate()
	_untouched = water.bed.duplicate()
	for index: int in _earth.size():
		bare.append(_worn_by_water(_middle(index)))
	_let_the_springs_run()
	_fill_the_brook()
	_fill_the_pond()


func height_at(spot: Vector2) -> float:
	return _between_the_cells(water.bed, spot)


func depth_at(spot: Vector2) -> float:
	return _between_the_cells(water.depth, spot)


func current_at(spot: Vector2) -> Vector2:
	return water.current_at(cell_at(spot))


func earth_at(index: int) -> float:
	return _earth[index]


func cell_at(spot: Vector2) -> int:
	var at: Vector2i = _cell_of(spot)
	return at.y * water.columns + at.x


func can_dig(spot: Vector2) -> bool:
	var here: int = cell_at(spot)
	return _earth[here] > _untouched[here] - DEEPEST and stone_over(spot, SPADE_REACH) == null


func can_heap(spot: Vector2) -> bool:
	return water.bed[cell_at(spot)] < _untouched[cell_at(spot)] + HIGHEST


func dig(spot: Vector2) -> void:
	_move_earth(spot, -SPADEFUL)


func heap(spot: Vector2) -> void:
	_move_earth(spot, SPADEFUL)


func lay(stone: BrookStone, spot: Vector2) -> void:
	stone.spot = spot
	stones.append(stone)
	_settle(spot)


func lift(stone: BrookStone) -> void:
	stones.erase(stone)
	_settle(stone.spot)


func stone_over(spot: Vector2, reach: float) -> BrookStone:
	var over: Array[BrookStone] = stones.filter(func(stone: BrookStone) -> bool: return stone.spot.distance_to(spot) < reach)
	return over.back() if not over.is_empty() else null


func is_covered(stone: BrookStone) -> bool:
	return stones.slice(stones.find(stone) + 1).any(func(other: BrookStone) -> bool: return other.spot.distance_to(stone.spot) < STONE_REACH and other.base > stone.base + STONE_TALL * 0.5)


static func _worn_by_water(spot: Vector2) -> float:
	return 1.0 - smoothstep(-0.05, 0.4, minf(BrookPlan.distance_to_water(spot), BrookPlan.distance_to_old_bed(spot)))


func _let_the_springs_run() -> void:
	var mouths: Array[int] = []
	for column: int in water.columns:
		if BrookPlan.distance_to_brook(BrookPlan.middle_of(column, 2)) < 0.0:
			mouths.append(2 * water.columns + column)
	for mouth: int in mouths:
		water.pour(mouth, BrookPlan.map["spring"] / mouths.size())


func _fill_the_brook() -> void:
	for index: int in _earth.size():
		if BrookPlan.distance_to_brook(_middle(index)) < 0.0:
			water.depth[index] = BROOK_DEPTH


func _fill_the_pond() -> void:
	var inside: Array[int] = []
	for index: int in _earth.size():
		if BrookPlan.distance_to_pond(_middle(index)) < 0.3:
			inside.append(index)
	water.fill_to(BrookPlan.pond_level(), inside)


func _move_earth(spot: Vector2, by: float) -> void:
	for index: int in _cells_around(spot, SPADE_REACH):
		var share: float = 1.0 - smoothstep(SPADE_REACH * 0.35, SPADE_REACH, _middle(index).distance_to(spot))
		_earth[index] = maxf(_earth[index] + by * share, _untouched[index] - DEEPEST - SPADEFUL)
		bare[index] = maxf(bare[index], share)
	_settle(spot)


func _settle(spot: Vector2) -> void:
	var touched: Array[int] = _cells_around(spot, maxf(SPADE_REACH, STONE_REACH) * 2.5)
	for index: int in touched:
		_raise_to(index, _earth[index])
	for stone: BrookStone in stones:
		if stone.spot.distance_to(spot) < SPADE_REACH * 4.0:
			stone.base = _what_it_rests_on(stone)
			for index: int in _cells_around(stone.spot, STONE_REACH):
				_raise_to(index, maxf(water.bed[index], stone.base + STONE_TALL))
	version += 1


func _what_it_rests_on(stone: BrookStone) -> float:
	var top: float = _between_the_cells(_earth, stone.spot)
	for under: BrookStone in stones.slice(0, stones.find(stone)):
		if under.spot.distance_to(stone.spot) < RESTS_ON_WITHIN:
			top = maxf(top, under.base + STONE_TALL)
	return top


func _raise_to(index: int, height: float) -> void:
	water.depth[index] = maxf(0.0, water.depth[index] - maxf(0.0, height - water.bed[index]))
	water.bed[index] = height


func _cells_around(spot: Vector2, reach: float) -> Array[int]:
	var found: Array[int] = []
	var from: Vector2i = _cell_of(spot - Vector2.ONE * reach)
	var to: Vector2i = _cell_of(spot + Vector2.ONE * reach)
	for row: int in range(from.y, to.y + 1):
		for column: int in range(from.x, to.x + 1):
			if BrookPlan.middle_of(column, row).distance_to(spot) < reach:
				found.append(row * water.columns + column)
	return found


func _cell_of(spot: Vector2) -> Vector2i:
	return Vector2i(((spot - _corner) / water.cell).floor()).clamp(Vector2i.ONE, Vector2i(water.columns - 2, water.rows - 2))


func _middle(index: int) -> Vector2:
	return BrookPlan.middle_of(index % water.columns, index / water.columns)


func _between_the_cells(grid: PackedFloat32Array, spot: Vector2) -> float:
	var at: Vector2 = ((spot - _corner) / water.cell - Vector2.ONE * 0.5).clamp(Vector2.ZERO, Vector2(water.columns - 1.01, water.rows - 1.01))
	var column: int = int(at.x)
	var row: int = int(at.y)
	var index: int = row * water.columns + column
	return lerpf(lerpf(grid[index], grid[index + 1], at.x - column), lerpf(grid[index + water.columns], grid[index + water.columns + 1], at.x - column), at.y - row)
