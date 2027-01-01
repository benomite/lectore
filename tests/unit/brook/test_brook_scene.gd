extends GutTest

var _scene: BrookScene


func before_each() -> void:
	_scene = load("res://scenes/brook/brook_scene.tscn").instantiate()
	add_child_autofree(_scene)
	await wait_process_frames(3)


func _stand_before(spot: Vector2, from: Vector2) -> void:
	var here: Vector2 = spot + spot.direction_to(from) * BrookHand.LOOKS_AHEAD
	var way: Vector2 = here.direction_to(spot)
	_scene.postman().global_position = Vector3(here.x, _scene.ground.height_at(here), here.y)
	_scene._camera.look_from(atan2(-way.x, -way.y) + BrookHand.WORKS_BESIDE_HIM, 0.9)
	_scene._camera.arrive()
	await wait_process_frames(2)


func _act() -> void:
	_scene.act()
	await wait_until(func() -> bool: return not _scene.hand.is_busy, 3.0)


func test_a_stone_is_taken_carried_and_laid_in_the_brook_where_it_raises_the_bed() -> void:
	var stone: BrookStone = _scene.ground.stones[-1]
	await _stand_before(stone.spot, stone.spot + Vector2(2.0, 0.0))
	var chosen: BrookStone = _scene.hand.stone_at_hand()
	await _act()
	assert_same(_scene.hand.held, chosen)
	await _stand_before(Vector2(4.6, -1.0), Vector2(2.0, -1.0))
	var spot: Vector2 = _scene.hand.aim()
	var before: float = _scene.ground.height_at(spot)
	await _act()
	assert_null(_scene.hand.held)
	assert_gt(_scene.ground.height_at(spot), before + 0.2)


func test_a_clod_dug_here_is_put_back_there() -> void:
	await _stand_before(Vector2(-4.0, -5.2), Vector2(-2.0, -4.0))
	var spot: Vector2 = _scene.hand.aim()
	var before: float = _scene.ground.height_at(spot)
	await _act()
	assert_lt(_scene.ground.height_at(spot), before - 0.1)
	await _act()
	assert_almost_eq(_scene.ground.height_at(spot), before, 0.02)
	assert_null(_scene.hand.held)


func test_the_notebook_opens_and_gives_him_back_his_legs_once_closed() -> void:
	await _stand_before(BrookPlan.spot("notebook"), BrookPlan.spot("arrival"))
	_scene.act()
	assert_true(_scene.page.visible)
	assert_false(_scene.postman().controlled)
	_scene.page.closed.emit()
	assert_true(_scene.postman().controlled)


func test_the_wheel_waits_while_its_bed_is_dry() -> void:
	await wait_seconds(0.5)
	assert_eq(_scene.wheel.speed, 0.0)
