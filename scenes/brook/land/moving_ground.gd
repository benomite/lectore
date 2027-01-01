class_name MovingGround
extends RefCounted

const SPADEFUL: float = 0.22
const SPADE_REACH: float = 0.62
const SETTLES_WITHIN: float = 1.6
const RESTS_ON_WITHIN: float = 0.3
const DEEPEST: float = 0.75
const HIGHEST: float = 1.1
const BROOK_DEPTH: float = 0.2
const CURRENT_CARRIES_EARTH: float = 0.22
const WASHED_BY_THE_CURRENT: float = 0.07
const NOTHING_LEFT: float = 0.002
const WETS_THE_EARTH: float = 0.04
const SOFTENS_THE_EARTH: float = 0.3
const SLUMPS_LIKE_A_CURRENT_OF: float = 0.6
const MUDDIES_THE_WATER: float = 0.5

var water: FlowingWater
var bare: PackedFloat32Array = PackedFloat32Array()
var pieces: Array[BrookPiece] = []
var loose: Dictionary[int, float] = {}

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


func live_once() -> void:
	water.flow_once()
	_wash_the_loose_earth(FlowingWater.STEP)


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
	return _earth[here] > _untouched[here] - DEEPEST and not pieces.any(func(piece: BrookPiece) -> bool: return piece.covers(spot))


func can_heap(spot: Vector2) -> bool:
	return water.bed[cell_at(spot)] < _untouched[cell_at(spot)] + HIGHEST


func dig(spot: Vector2) -> void:
	_move_earth(spot, -SPADEFUL)


func heap(spot: Vector2) -> void:
	_move_earth(spot, SPADEFUL)


func lay(piece: BrookPiece, spot: Vector2, turned: float = 0.0) -> void:
	piece.spot = spot
	piece.turned = turned
	pieces.append(piece)
	_settle(spot)


func lift(piece: BrookPiece) -> void:
	pieces.erase(piece)
	_settle(piece.spot)


func is_covered(piece: BrookPiece) -> bool:
	return pieces.slice(pieces.find(piece) + 1).any(func(other: BrookPiece) -> bool: return other.gap_to(piece.spot) < piece.thick and other.base > piece.base + piece.tall * 0.5)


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
		_remember_what_is_loose(index, by * share)
		bare[index] = maxf(bare[index], share)
	_settle(spot)


func _remember_what_is_loose(index: int, added: float) -> void:
	var left: float = clampf(loose.get(index, 0.0) + added, 0.0, maxf(0.0, _earth[index] - _untouched[index]))
	if left > NOTHING_LEFT:
		loose[index] = left
	else:
		loose.erase(index)


func _wash_the_loose_earth(seconds: float) -> void:
	for index: int in loose.keys():
		var pull: float = maxf(_strongest_current_beside(index), SLUMPS_LIKE_A_CURRENT_OF if _stands_in_deep_water(index) else 0.0)
		if water.bed[index] > _earth[index] + NOTHING_LEFT or pull < CURRENT_CARRIES_EARTH:
			continue
		var taken: float = minf(loose[index], pull * WASHED_BY_THE_CURRENT * seconds)
		_shift_earth(index, -taken)
		var lower: int = _lowest_beside(index)
		if not _is_at_the_edge(lower):
			_shift_earth(lower, taken * (1.0 - MUDDIES_THE_WATER))


func _shift_earth(index: int, by: float) -> void:
	var is_under_a_piece: bool = water.bed[index] > _earth[index] + NOTHING_LEFT
	_earth[index] += by
	_remember_what_is_loose(index, by)
	_raise_to(index, maxf(water.bed[index], _earth[index]) if is_under_a_piece else _earth[index])


func _around(index: int) -> Array[int]:
	return [index - 1, index + 1, index - water.columns, index + water.columns]


func _stands_in_deep_water(index: int) -> bool:
	return _around(index).any(func(beside: int) -> bool: return water.depth[beside] > SOFTENS_THE_EARTH)


func _lowest_beside(index: int) -> int:
	var lowest: int = index
	for beside: int in _around(index):
		if water.bed[beside] < water.bed[lowest]:
			lowest = beside
	return lowest


func _strongest_current_beside(index: int) -> float:
	var strongest: float = water.current_at(index).length()
	for beside: int in _around(index):
		if water.depth[beside] > WETS_THE_EARTH:
			strongest = maxf(strongest, water.current_at(beside).length())
	return strongest


func _is_at_the_edge(index: int) -> bool:
	var at: Vector2i = Vector2i(index % water.columns, index / water.columns)
	return at.x < 2 or at.y < 3 or at.x > water.columns - 3 or at.y > water.rows - 3


func _settle(spot: Vector2) -> void:
	for index: int in _cells_around(spot, SETTLES_WITHIN):
		_raise_to(index, _earth[index])
	for piece: BrookPiece in pieces:
		if piece.spot.distance_to(spot) < SETTLES_WITHIN * 2.0:
			piece.base = _what_it_rests_on(piece)
			for index: int in _cells_around(piece.spot, piece.half_long + piece.thick):
				if piece.covers(_middle(index)):
					_raise_to(index, maxf(water.bed[index], piece.base + piece.tall))


func _what_it_rests_on(piece: BrookPiece) -> float:
	var top: float = _between_the_cells(_earth, piece.spot)
	for under: BrookPiece in pieces.slice(0, pieces.find(piece)):
		if under.gap_to(piece.spot) < RESTS_ON_WITHIN:
			top = maxf(top, under.base + under.tall)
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
