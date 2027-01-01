extends GutTest

const YARD: PackedScene = preload("res://scenes/mechanisms/yard/building_yard.tscn")
const ROUND_THE_POND: Vector2 = Vector2(-5.375, 0.0)

var _yard: BuildingYard
var _builder: YardBuilder


func before_each() -> void:
	_yard = YARD.instantiate()
	add_child_autofree(_yard)
	_yard.postman().controlled = false
	_builder = YardBuilder.new(self, _yard)
	await wait_process_frames(2)


func test_cogs_and_shafts_laid_by_hand_ring_the_bell_by_themselves() -> void:
	await _builder.put(MachinePart.SHAFT, Vector2(-6.5, 0.0))
	await _builder.put(MachinePart.BIG_COG, ROUND_THE_POND)
	await _builder.put(MachinePart.BIG_COG, Vector2(-4.625, -0.75))
	await _builder.put(MachinePart.SHAFT, Vector2(-4.625, -1.9))
	await _builder.put(MachinePart.CRANK, Vector2(-4.625, -3.0))
	await _builder.tie(Vector2(-4.625, -3.0), YardPlan.spot("belfry"))
	await _expect_the_bell_to_ring()


func test_pulleys_and_ropes_ring_the_same_bell_another_way() -> void:
	await _builder.put(MachinePart.PULLEY, Vector2(-7.375, 0.0))
	await _builder.put(MachinePart.PULLEY, Vector2(-5.5, -4.5))
	await _builder.tie(Vector2(-7.375, 0.0), Vector2(-5.5, -4.5))
	await _builder.put(MachinePart.SHAFT, Vector2(-4.375, -4.5))
	await _builder.put(MachinePart.SHAFT, Vector2(-2.375, -4.5))
	await _builder.put(MachinePart.CRANK, Vector2(-1.25, -4.5))
	await _builder.tie(Vector2(-1.25, -4.5), YardPlan.spot("belfry"))
	await _expect_the_bell_to_ring()


func test_the_heavy_basket_can_be_raised_with_the_parts_lying_in_the_yard() -> void:
	await _builder.put(MachinePart.PULLEY, Vector2(-7.375, 0.0))
	await _builder.put(MachinePart.PULLEY, Vector2(-4.0, 3.0))
	await _builder.tie(Vector2(-7.375, 0.0), Vector2(-4.0, 3.0))
	for middle: float in [-2.875, -0.875, 1.125, 3.125]:
		await _builder.put(MachinePart.SHAFT, Vector2(middle, 3.0))
	await _builder.put(MachinePart.SMALL_COG, Vector2(4.25, 3.0))
	await _builder.put(MachinePart.BIG_COG, Vector2(4.375, 2.0))
	watch_signals(_yard.hoist)
	await wait_seconds(30.0)
	assert_signal_emitted(_yard.hoist, "arrived")


func test_a_pulley_set_down_alone_faces_the_rope_that_follows_the_walk() -> void:
	await _builder.pick_up(MachinePart.PULLEY)
	await _builder.aim_at(Vector2(0.0, -2.0), Vector2.UP)
	assert_eq(_yard.hand.plan().axis, Vector2.RIGHT)


func test_every_part_taken_back_can_be_used_again_and_no_rope_is_lost() -> void:
	var ropes: int = _count(PartShapes.ROPE)
	await _builder.put(MachinePart.PULLEY, Vector2(-7.375, 0.0))
	await _builder.put(MachinePart.PULLEY, Vector2(-5.5, -4.5))
	await _builder.tie(Vector2(-7.375, 0.0), Vector2(-5.5, -4.5))
	assert_eq(_count(PartShapes.ROPE), ropes - 1)
	await _builder._stand(Vector2(-5.5, -3.3), Vector2.UP)
	_yard.act()
	await _builder._hands_are_free()
	assert_eq(_yard.hand.held.kind, MachinePart.PULLEY)
	assert_eq(_count(PartShapes.ROPE), ropes)
	assert_true(_yard.hand.let_go())
	assert_null(_yard.hand.held)


func test_the_heavy_basket_stalls_the_bare_wheel_and_rises_once_slowed_down() -> void:
	var hoist: Vector2 = YardPlan.spot("hoist")
	_yard.machine.add(MachinePart.of(MachinePart.PULLEY, Vector2(-7.375, 0.0), Vector2.RIGHT))
	var far: MachinePart = MachinePart.of(MachinePart.PULLEY, hoist + Vector2(-0.625, 0.0), Vector2.RIGHT)
	_yard.machine.add(far)
	_yard.machine.tie(MachineRope.belt(_yard.machine.parts[-2], far))
	assert_true(_yard.machine.is_blocked())
	_yard.machine.take_away(far)
	_yard.machine.add(MachinePart.of(MachinePart.BIG_COG, hoist + Vector2(-0.625, 0.0), Vector2.RIGHT))
	_yard.machine.add(MachinePart.of(MachinePart.SMALL_COG, hoist + Vector2(-0.625, -1.0), Vector2.RIGHT))
	var near: MachinePart = MachinePart.of(MachinePart.PULLEY, hoist + Vector2(-0.875, -1.0), Vector2.RIGHT)
	_yard.machine.add(near)
	_yard.machine.tie(MachineRope.belt(_yard.machine.parts.filter(func(part: MachinePart) -> bool: return part.kind == MachinePart.PULLEY)[0], near))
	assert_false(_yard.machine.is_blocked())
	await wait_seconds(1.5)
	assert_gt(_yard.hoist.lifted, 0.02)


func test_nothing_can_be_built_in_the_water_nor_on_the_postman() -> void:
	assert_false(_yard.may_stand(MachinePart.of(MachinePart.SHAFT, Vector2(-2.7, 0.0), Vector2.RIGHT)))
	_yard.postman().global_position = YardPlan.on_ground(Vector2(0.0, -2.0))
	assert_false(_yard.may_stand(MachinePart.of(MachinePart.SHAFT, Vector2(0.0, -2.0), Vector2.RIGHT)))
	assert_true(_yard.may_stand(MachinePart.of(MachinePart.SHAFT, Vector2(3.0, -2.0), Vector2.RIGHT)))


func test_a_part_lying_by_the_notebook_is_taken_when_it_is_what_one_looks_at() -> void:
	var desk: Vector2 = YardPlan.spot("notebook")
	_yard.hand.lay(MachinePart.PULLEY, YardPlan.on_ground(desk + Vector2(-1.0, 0.0)), 0.0)
	await _builder._stand(desk + Vector2(-1.0, 0.8), Vector2.UP)
	_yard.act()
	assert_false(_yard.page.visible)
	assert_eq(_yard.hand.held.kind, MachinePart.PULLEY)


func test_the_notebook_opens_as_a_page_and_gives_the_hands_back() -> void:
	_yard.postman().global_position = YardPlan.on_ground(YardPlan.spot("notebook") + Vector2(0.0, 0.8))
	await wait_process_frames(2)
	_yard.act()
	assert_true(_yard.page.visible)


func _count(kind: StringName) -> int:
	return _yard.hand.pieces.filter(func(piece: BuildingPiece) -> bool: return piece.kind == kind).size()


func _expect_the_bell_to_ring() -> void:
	assert_eq(_yard.machine.points.filter(func(point: PullPoint) -> bool: return not _yard.machine.ropes_on(point).is_empty()), [_yard.bell.point], "the rope is tied to the bell")
	watch_signals(_yard.bell)
	await wait_seconds(7.0)
	assert_signal_emitted(_yard.bell, "rang", "strain %s, ratios %s" % [_yard.machine.strain, _yard.machine.parts.map(func(part: MachinePart) -> float: return part.ratio)])
