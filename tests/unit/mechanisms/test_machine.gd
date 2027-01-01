extends GutTest

const EAST: Vector2 = Vector2.RIGHT
const SOUTH: Vector2 = Vector2.DOWN

var _machine: Machine


func before_each() -> void:
	_machine = Machine.new(MachinePart.fixed(Vector2.ZERO, EAST))


func _put(kind: StringName, spot: Vector2, axis: Vector2 = EAST) -> MachinePart:
	var part: MachinePart = MachinePart.of(kind, spot, axis)
	_machine.add(part)
	return part


func test_a_shaft_end_to_end_with_the_wheel_turns_with_it() -> void:
	var shaft: MachinePart = _put(MachinePart.SHAFT, Vector2(1.5, 0.0))
	assert_eq(shaft.ratio, 1.0)


func test_a_part_laid_apart_stays_still() -> void:
	assert_false(_put(MachinePart.SHAFT, Vector2(3.0, 0.0)).is_turning())


func test_two_cogs_side_by_side_turn_opposite_ways() -> void:
	_put(MachinePart.BIG_COG, Vector2(0.625, 0.0))
	assert_eq(_put(MachinePart.BIG_COG, Vector2(0.625, 1.5)).ratio, -1.0)


func test_a_small_cog_pushed_by_a_big_one_turns_three_times_faster() -> void:
	_put(MachinePart.BIG_COG, Vector2(0.625, 0.0))
	assert_almost_eq(absf(_put(MachinePart.SMALL_COG, Vector2(0.625, 1.0)).ratio), 3.0, 0.001)


func test_cogs_whose_teeth_visibly_touch_turn_together_even_slightly_out_of_line() -> void:
	_put(MachinePart.SMALL_COG, Vector2(0.625, 0.0))
	assert_ne(_put(MachinePart.BIG_COG, Vector2(0.75, 1.0)).ratio, 0.0)


func test_cogs_at_right_angles_take_the_motion_round_a_corner() -> void:
	_put(MachinePart.BIG_COG, Vector2(0.625, 0.0))
	var corner: MachinePart = _put(MachinePart.BIG_COG, Vector2(1.375, 0.75), SOUTH)
	assert_eq(absf(corner.ratio), 1.0)
	assert_eq(_put(MachinePart.SHAFT, Vector2(1.375, 1.875), SOUTH).ratio, corner.ratio)


func test_every_place_offered_beside_a_part_really_passes_the_motion_on() -> void:
	for host: StringName in [MachinePart.SHAFT, MachinePart.BIG_COG, MachinePart.SMALL_COG, MachinePart.PULLEY]:
		for guest: StringName in [MachinePart.SHAFT, MachinePart.BIG_COG, MachinePart.SMALL_COG, MachinePart.CRANK]:
			var beside: MachinePart = MachinePart.of(host, Vector2(4.0, 4.0), SOUTH)
			for place: MachinePart in MachineJoints.places_for(guest, beside):
				assert_ne(MachineJoints.passed_on(beside, place), 0.0, "%s on %s at %s" % [guest, host, place.spot])
				assert_false(MachineJoints.overlap(beside, place), "%s in %s at %s" % [guest, host, place.spot])


func test_teeth_fall_into_the_gaps_and_stay_there_while_turning() -> void:
	for guest: StringName in [MachinePart.BIG_COG, MachinePart.SMALL_COG]:
		for place: MachinePart in MachineJoints.places_for(guest, MachinePart.of(MachinePart.BIG_COG, Vector2(0.625, 0.0), EAST)):
			before_each()
			var host: MachinePart = _put(MachinePart.BIG_COG, Vector2(0.625, 0.0))
			if not _machine.has_room_for(place) or MachineJoints._contact(host, place).is_empty():
				continue
			_machine.add(place)
			for moment: int in 5:
				_machine.advance(0.37)
				assert_almost_eq(_gap_share(host, place), 0.5, 0.01, "%s at %s" % [guest, place.spot])


func _gap_share(host: MachinePart, guest: MachinePart) -> float:
	var contact: Array[Vector2] = MachineJoints._contact(host, guest)
	var shares: Array[float] = []
	for side: Array in [[host, contact[0]], [guest, contact[1]]]:
		var cog: MachinePart = side[0]
		shares.append((signf(side[1].dot(cog.across())) * PI * 0.5 - cog.angle) / (TAU / cog.teeth()))
	return fposmod(shares[1] - shares[0] * signf(guest.ratio * host.ratio), 1.0)


func test_a_rope_between_two_pulleys_carries_the_motion_far_away() -> void:
	var near: MachinePart = _put(MachinePart.PULLEY, Vector2(0.625, 0.0))
	var far: MachinePart = _put(MachinePart.PULLEY, Vector2(0.625, 6.0))
	assert_false(far.is_turning())
	_machine.tie(MachineRope.belt(near, far))
	assert_eq(far.ratio, 1.0)


func test_taking_a_part_away_stops_what_followed_and_gives_its_ropes_back() -> void:
	var near: MachinePart = _put(MachinePart.PULLEY, Vector2(0.625, 0.0))
	var far: MachinePart = _put(MachinePart.PULLEY, Vector2(0.625, 6.0))
	_machine.tie(MachineRope.belt(near, far))
	assert_eq(_machine.take_away(near).size(), 1)
	assert_false(far.is_turning())
	assert_eq(_machine.ropes.size(), 0)


func test_a_crank_pulls_and_lets_go_once_a_turn() -> void:
	var bell: PullPoint = PullPoint.at(Vector2(0.625, 3.0), 1.5, 0.3)
	_machine.points.append(bell)
	_machine.tie(MachineRope.tug(_put(MachinePart.CRANK, Vector2(0.625, 0.0)), bell))
	var pulls: int = 0
	var was_pulled: bool = false
	for step: int in int(TAU * 2.0 / Machine.WHEEL_SPEED / 0.05):
		_machine.advance(0.05)
		if bell.pulled > 0.9 and not was_pulled:
			pulls += 1
		was_pulled = bell.pulled > 0.9
	assert_eq(pulls, 2)


func test_a_rope_only_ties_what_it_can_move() -> void:
	var pulley: MachinePart = MachinePart.of(MachinePart.PULLEY, Vector2.ZERO, EAST)
	var crank: MachinePart = MachinePart.of(MachinePart.CRANK, Vector2.ZERO, EAST)
	var bell: PullPoint = PullPoint.at(Vector2(0.5, 3.0), 1.5, 0.3)
	assert_not_null(MachineRope.between(bell, crank))
	assert_not_null(MachineRope.between(pulley, MachinePart.of(MachinePart.PULLEY, Vector2(1.0, 3.0), EAST)))
	assert_null(MachineRope.between(pulley, MachinePart.of(MachinePart.PULLEY, Vector2(3.0, 0.0), EAST)), "along its own axle")
	assert_null(MachineRope.between(pulley, MachinePart.of(MachinePart.PULLEY, Vector2(0.0, 9.0), EAST)), "too far")
	assert_null(MachineRope.between(pulley, bell))
	assert_null(MachineRope.between(pulley, pulley))
	assert_null(MachineRope.between(crank, pulley))


func test_what_is_too_heavy_holds_the_wheel_until_a_big_cog_slows_it_down() -> void:
	_put(MachinePart.SHAFT, Vector2(1.5, 0.0))
	_machine.add(MachinePart.fixed(Vector2(3.0, 0.0), EAST, 2.0))
	assert_true(_machine.is_blocked())
	_machine.advance(5.0)
	assert_eq(_machine.speed, 0.0)
	before_each()
	_put(MachinePart.SMALL_COG, Vector2(0.625, 0.0))
	_put(MachinePart.BIG_COG, Vector2(0.625, 1.0))
	_machine.add(MachinePart.fixed(Vector2(1.25, 1.0), EAST, 2.0))
	assert_false(_machine.is_blocked())


func test_a_wheel_held_by_too_heavy_a_load_visibly_struggles_without_going_anywhere() -> void:
	var shaft: MachinePart = _put(MachinePart.SHAFT, Vector2(1.5, 0.0))
	_machine.add(MachinePart.fixed(Vector2(3.0, 0.0), EAST, 2.0))
	_machine.advance(5.0)
	var held_at: float = shaft.angle
	var farthest: float = 0.0
	for moment: int in 200:
		_machine.advance(0.016)
		farthest = maxf(farthest, absf(shaft.angle - held_at))
	assert_between(farthest, 0.02, Machine.SHUDDER * 2.0)


func test_a_ring_of_cogs_that_fight_each_other_jams_without_breaking() -> void:
	var near: MachinePart = _put(MachinePart.PULLEY, Vector2(0.625, 0.0))
	_put(MachinePart.BIG_COG, Vector2(0.875, 0.0))
	_put(MachinePart.BIG_COG, Vector2(0.875, 1.5))
	var far: MachinePart = _put(MachinePart.PULLEY, Vector2(0.625, 1.5))
	_machine.tie(MachineRope.belt(near, far))
	assert_true(_machine.is_jammed)
	_machine.untie(_machine.ropes[0])
	assert_false(_machine.is_blocked())
