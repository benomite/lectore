extends GutTest

const MILL: PackedScene = preload("res://scenes/mill/mill.tscn")
const STEP: float = 1.0 / 60.0

var _mill: MillScene


func before_each() -> void:
	_mill = MILL.instantiate() as MillScene
	_mill.save_dir = ""
	add_child_autofree(_mill)
	await wait_physics_frames(2)


func _any(kind: StringName) -> LooseThing:
	return _mill.loose.all.filter(func(thing: LooseThing) -> bool: return thing.kind == kind).front()


func _put_on_the_water(thing: LooseThing, spot: Vector2) -> void:
	thing.position = Vector3(spot.x, _mill.loose.place.water_level_at(spot) + 0.3, spot.y)
	thing.let_go(Vector3.ZERO)


func _let_time_pass(thing: LooseThing, seconds: float, until: Callable = func() -> bool: return false) -> void:
	for i: int in roundi(seconds / STEP):
		_mill.works.advance(STEP)
		thing.advance(STEP)
		if until.call():
			return


func _fill_the_pond() -> void:
	_mill.works.small_gate_open = false
	for i: int in 800:
		_mill.works.advance(0.1)


func _stand_beside(thing: LooseThing) -> void:
	_mill.postman().global_position = MillRelief.on_walkway(thing.position + Vector3(0.5, 0.0, 0.3))
	await wait_physics_frames(3)


func test_every_small_thing_lies_where_the_postman_can_walk_to_it() -> void:
	for thing: LooseThing in _mill.loose.all:
		var spot: Vector2 = Vector2(thing.position.x, thing.position.z)
		assert_true(MillPlan.is_in_the_meadow(spot), "%s %s" % [thing.kind, spot])
		assert_eq(_mill.loose.place.depth_at(spot), 0.0, "%s %s lies dry" % [thing.kind, spot])
		var query: PhysicsPointQueryParameters3D = PhysicsPointQueryParameters3D.new()
		query.position = thing.position + Vector3.UP * 0.2
		query.collision_mask = LoosePlace.STOPS_THINGS
		assert_eq(thing.get_world_3d().direct_space_state.intersect_point(query).size(), 0, "%s %s is not inside something" % [thing.kind, spot])


func test_the_same_button_picks_up_then_throws_and_nothing_disappears() -> void:
	var pebble: LooseThing = _any(&"pebble")
	await _stand_beside(pebble)
	pebble = _mill.hand.at_hand()
	_mill.act()
	await wait_seconds(PlayingHand.GRASPS_AT + 0.6)
	assert_eq(_mill.hand.held, pebble)
	assert_true(pebble.is_visible_in_tree())
	_mill.act()
	await wait_seconds(0.8)
	assert_null(_mill.hand.held)
	assert_eq(pebble.get_parent(), _mill.loose)
	await wait_seconds(3.0)
	assert_eq(pebble.state, LooseThing.State.RESTING, "it stays where it fell")
	assert_true(pebble.visible)


func test_looking_at_ones_feet_puts_the_thing_down() -> void:
	var apple: LooseThing = _any(&"apple")
	await _stand_beside(apple)
	_mill.act()
	await wait_seconds(PlayingHand.GRASPS_AT + 0.6)
	_mill._camera.look_from(0.0, 1.0)
	_mill.act()
	await wait_seconds(PlayingHand.GRASPS_AT + 1.0)
	assert_null(_mill.hand.held)
	assert_lt(apple.position.distance_to(_mill.postman().global_position), 1.6)


func test_a_letter_to_read_comes_before_a_pebble_in_the_hand() -> void:
	var pebble: LooseThing = _any(&"pebble")
	await _stand_beside(pebble)
	pebble = _mill.hand.at_hand()
	_mill.act()
	await wait_seconds(PlayingHand.GRASPS_AT + 0.6)
	_mill.postman().global_position = _mill.curiosities.of_kind(&"for_sale").global_position + Vector3(0.0, 0.0, 0.9)
	_mill.act()
	assert_true(_mill.page.visible)
	assert_eq(_mill.hand.held, pebble, "one keeps what one holds while reading")


func test_a_pebble_sinks_and_an_apple_floats() -> void:
	var river: Vector2 = Vector2(3.0, 11.2)
	var pebble: LooseThing = _any(&"pebble")
	var apple: LooseThing = _any(&"apple")
	for thing: LooseThing in [pebble, apple]:
		_put_on_the_water(thing, river)
		_let_time_pass(thing, 4.0)
	assert_eq(pebble.state, LooseThing.State.RESTING)
	assert_lt(pebble.position.y, MillRelief.RIVER_LEVEL)
	assert_eq(apple.state, LooseThing.State.AFLOAT)
	assert_almost_eq(apple.position.y, MillRelief.RIVER_LEVEL, 0.1)


func test_the_river_carries_an_apple_under_the_bridge_and_out_of_sight() -> void:
	var apple: LooseThing = _any(&"apple")
	watch_signals(apple)
	_put_on_the_water(apple, Vector2(14.0, 11.0))
	_let_time_pass(apple, 60.0)
	assert_lt(apple.position.x, MillPlan.bridge.middle.x)
	assert_eq(apple.state, LooseThing.State.AFLOAT)
	_let_time_pass(apple, 200.0, func() -> bool: return absf(apple.position.x) > LooseThing.OUT_OF_SIGHT)
	assert_signal_emitted(apple, "washed_away")


func test_when_the_small_gate_is_open_the_pond_sends_an_apple_through_the_meadow_to_the_river() -> void:
	for start: Vector2 in [Vector2(14.5, -9.5), Vector2(8.0, -11.0), Vector2(17.5, -13.0), Vector2(9.5, -14.0)]:
		var apple: LooseThing = _any(&"apple")
		_put_on_the_water(apple, start)
		_let_time_pass(apple, 300.0, func() -> bool: return MillPlan.river.distance_to(Vector2(apple.position.x, apple.position.z)) < 0.0)
		assert_lt(MillPlan.river.distance_to(Vector2(apple.position.x, apple.position.z)), 0.0, "from %s it stopped at %s" % [start, apple.position])


func test_the_channel_to_the_small_gate_leaves_no_pocket_to_get_trapped_in() -> void:
	for x: float in [13.4, 14.0, 14.6]:
		assert_gt(MillRelief.height_at(Vector2(x, -6.75)), 1.5, "the bank is whole against the masonry at %.1f" % x)


func test_a_held_wheel_stops_the_apple_and_a_free_one_carries_it_over_to_the_river() -> void:
	_fill_the_pond()
	_mill.works.big_gate_open = true
	var apple: LooseThing = _any(&"apple")
	_put_on_the_water(apple, Vector2(8.0, -11.0))
	_let_time_pass(apple, 90.0)
	assert_eq(apple.state, LooseThing.State.CARRIED)
	assert_almost_eq(apple.position.y, MillWaters.HEADRACE_WATER, 0.05, "it waits before the held wheel")
	_mill.works.brake_on = false
	_let_time_pass(apple, 60.0)
	assert_eq(apple.state, LooseThing.State.AFLOAT)
	assert_gt(apple.position.z, MillPlan.spot("wheel").y, "the wheel has carried it over")
	assert_almost_eq(apple.position.y, MillRelief.RIVER_LEVEL, 0.1)


func test_a_flat_throw_makes_a_pebble_skip() -> void:
	var pebble: LooseThing = _any(&"pebble")
	watch_signals(pebble)
	pebble.position = Vector3(10.0, 0.1, 11.2)
	pebble.let_go(Vector3(-7.0, 0.5, 0.0))
	_let_time_pass(pebble, 6.0)
	assert_gt(get_signal_emit_count(pebble, "skipped"), 1)
	assert_signal_emit_count(pebble, "splashed", 1)


func test_nothing_goes_through_the_mill_nor_rests_in_the_air() -> void:
	var pebble: LooseThing = _any(&"pebble")
	for heading: int in 12:
		pebble.position = Vector3(-6.2, 1.2, 4.0)
		pebble.let_go(Vector3(5.0, 4.0, 0.0).rotated(Vector3.UP, TAU * heading / 12))
		_let_time_pass(pebble, 12.0)
		assert_eq(pebble.state, LooseThing.State.RESTING, "thrown toward %d" % heading)
		assert_false(MillPlan.house_plot().grow(-0.5).has_point(Vector2(pebble.position.x, pebble.position.z)))
		assert_almost_eq(pebble.position.y, _mill.loose.place.ground_under(pebble.position) + pebble.radius(), 0.05)


func test_a_pebble_rolling_down_against_a_wall_comes_to_rest_there() -> void:
	var pebble: LooseThing = _any(&"pebble")
	for along: int in 5:
		pebble.position = Vector3(3.3, 0.6, -3.6 + along * 0.6)
		pebble.let_go(Vector3(-0.8, 0.0, 0.0))
		_let_time_pass(pebble, 10.0)
		assert_eq(pebble.state, LooseThing.State.RESTING, "against the wheel race, at %s" % pebble.position)


func test_a_shaken_apple_tree_drops_real_apples_until_it_has_none_left() -> void:
	var before: int = _mill.loose.all.size()
	for i: int in 5:
		_mill.curiosities.shake_the_tree("AppleTrees", 0)
	assert_eq(_mill.loose.all.size() - before, LooseThings.APPLES_ON_A_TREE)
	var fallen: LooseThing = _mill.loose.all.back()
	_let_time_pass(fallen, 5.0)
	assert_eq(fallen.state, LooseThing.State.RESTING)


func test_the_ducks_come_to_see_an_apple_on_the_pond() -> void:
	_fill_the_pond()
	watch_signals(_mill._ducks)
	var apple: LooseThing = _any(&"apple")
	_put_on_the_water(apple, Vector2(12.0, -9.2))
	_let_time_pass(apple, 1.0)
	for i: int in 200:
		_mill._ducks.advance(0.1)
	assert_signal_emitted(_mill._ducks, "came_to_see")


func test_a_hen_comes_to_an_apple_on_the_ground() -> void:
	var hen: Critter = _mill.curiosities.critters(&"hen").front()
	var apple: LooseThing = _any(&"apple")
	apple.lie_at(Vector2(hen.position.x - 3.0, hen.position.z + 1.0))
	for i: int in 300:
		_mill.get_node("LivingAnswers")._process(STEP)
		hen.advance(0.05)
	assert_lt(Vector2(hen.position.x, hen.position.z).distance_to(Vector2(apple.position.x, apple.position.z)), 0.6)
