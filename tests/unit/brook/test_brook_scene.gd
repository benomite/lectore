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


func _take_the_spade() -> void:
	await _stand_before(BrookPlan.spot("spade"), BrookPlan.spot("arrival"))
	await _act()
	_scene.page.visible = false
	_scene.page.closed.emit()


func _lead_the_rope_to(hook: RopeHook) -> void:
	await _stand_before(AtHand.flat(_scene.rope.end()), Vector2(-10.0, 1.5))
	await _act()
	assert_same(_scene.hand.rope, _scene.rope)
	await _stand_before(hook.stands_at, Vector2(-9.0, 1.0))
	await _act()
	assert_same(_scene.rope.hooked_to, hook)


func _let_the_wheel_turn_for(seconds: float) -> void:
	for i: int in roundi(seconds / 0.05):
		_scene.wheel.angle = fposmod(_scene.wheel.angle + OldWheel.FASTEST * 0.05, TAU)
		_scene.rope._process(0.05)


func test_bare_hands_never_dig() -> void:
	await _stand_before(Vector2(-4.0, -5.2), Vector2(-2.0, -4.0))
	var before: float = _scene.ground.height_at(_scene.hand.aim())
	await _act()
	assert_eq(_scene.ground.height_at(_scene.hand.aim()), before)
	assert_true(_scene.hand.is_free())


func test_the_spade_is_taken_digs_and_gives_the_earth_back() -> void:
	await _take_the_spade()
	assert_eq(_scene.hand.spade.place, Spade.IN_HANDS)
	await _stand_before(Vector2(-4.0, -5.2), Vector2(-2.0, -4.0))
	var spot: Vector2 = _scene.hand.aim()
	var before: float = _scene.ground.height_at(spot)
	await _act()
	assert_true(_scene.hand.spade.is_loaded)
	assert_lt(_scene.ground.height_at(spot), before - 0.1)
	await _act()
	assert_false(_scene.hand.spade.is_loaded)
	assert_almost_eq(_scene.ground.height_at(spot), before, 0.02)


func test_a_spade_on_his_back_leaves_the_ground_alone() -> void:
	await _take_the_spade()
	_scene.hand.change_tool()
	await wait_until(func() -> bool: return not _scene.hand.is_busy, 3.0)
	assert_eq(_scene.hand.spade.place, Spade.ON_HIS_BACK)
	await _stand_before(Vector2(-4.0, -5.2), Vector2(-2.0, -4.0))
	var before: float = _scene.ground.height_at(_scene.hand.aim())
	await _act()
	assert_eq(_scene.ground.height_at(_scene.hand.aim()), before)


func test_taking_a_stone_slings_the_spade_which_comes_back_to_hand_afterwards() -> void:
	await _take_the_spade()
	var stone: BrookPiece = _scene.ground.pieces[3]
	await _stand_before(stone.spot, stone.spot + Vector2(0.0, 2.0))
	await _act()
	assert_not_null(_scene.hand.held)
	assert_eq(_scene.hand.spade.place, Spade.ON_HIS_BACK)
	await wait_seconds(0.6)
	var blade: Vector3 = _scene.postman().character().to_local(_scene.hand.spade.global_position)
	assert_gt(blade.y, 1.2, "the blade shows above his shoulder")
	assert_lt(blade.z, 0.0, "and behind him")
	await _stand_before(Vector2(-2.0, 2.0), Vector2(0.0, 2.0))
	await _act()
	assert_null(_scene.hand.held)
	assert_eq(_scene.hand.spade.place, Spade.IN_HANDS)


func test_the_wheel_rings_the_bell_it_is_roped_to() -> void:
	watch_signals(_scene.bell)
	_let_the_wheel_turn_for(10.0)
	assert_signal_not_emitted(_scene.bell, "struck")
	await _lead_the_rope_to(_scene.bell.hook)
	_let_the_wheel_turn_for(10.0)
	assert_signal_emitted(_scene.bell, "struck")


func test_the_bell_and_the_wheel_answer_a_bare_hand() -> void:
	watch_signals(_scene.bell)
	await _stand_before(_scene.bell.hook.stands_at, Vector2(-9.0, 2.0))
	await _act()
	await wait_seconds(1.0)
	assert_signal_emitted(_scene.bell, "struck")
	await _stand_before(Vector2(-4.6, 1.0), Vector2(-2.0, 1.0))
	_scene.act()
	assert_gt(_scene.wheel.speed, 0.3)


func test_a_log_can_be_sawn_by_hand_one_stroke_at_a_time() -> void:
	_scene.saw._receive(_log_of_his())
	await _stand_before(_scene.saw.hook.stands_at, Vector2(-8.0, -1.5))
	await _act()
	await wait_seconds(1.0)
	assert_eq(_scene.saw.strokes, 1.0)


func _log_of_his() -> Timber:
	var timber: Timber = Timber.whole_log()
	timber.is_held = true
	_scene.hand.add_child(timber)
	return timber


func test_the_wheel_saws_a_log_into_planks_he_can_take() -> void:
	var log_found: BrookPiece = _scene.ground.pieces.filter(func(piece: BrookPiece) -> bool: return piece is Timber)[0]
	await _stand_before(log_found.spot, Vector2(-7.0, -2.0))
	await _act()
	assert_true(_scene.hand.held is Timber)
	await _stand_before(AtHand.flat(_scene.saw.global_position), Vector2(-8.0, -1.5))
	await _act()
	assert_not_null(_scene.saw.log_on_it)
	await _lead_the_rope_to(_scene.saw.hook)
	_let_the_wheel_turn_for(50.0)
	assert_eq(_scene.saw.planks.size(), OldSaw.PLANKS_A_LOG)
	await _stand_before(AtHand.flat(_scene.saw.planks[0].global_position), Vector2(-8.5, -1.5))
	await _act()
	assert_eq(_scene.saw.planks.size(), OldSaw.PLANKS_A_LOG - 1)
	assert_false((_scene.hand.held as Timber).is_log)


func test_a_stone_is_taken_carried_and_laid_in_the_brook_where_it_raises_the_bed() -> void:
	var stone: BrookPiece = _scene.ground.pieces[3]
	await _stand_before(stone.spot, stone.spot + Vector2(2.0, 0.0))
	var chosen: Node3D = _scene.hand.at_hand().shown
	await _act()
	assert_same(_scene.hand.held, chosen)
	await _stand_before(Vector2(4.6, -1.0), Vector2(2.0, -1.0))
	var spot: Vector2 = _scene.hand.aim()
	var before: float = _scene.ground.height_at(spot)
	await _act()
	assert_null(_scene.hand.held)
	assert_gt(_scene.ground.height_at(spot), before + 0.2)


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


func test_the_notes_name_the_buttons_of_what_he_holds_a_mouse_or_a_pad() -> void:
	var profile_before: StringName = InputHints.profile
	InputHints.profile = InputHints.KEYBOARD
	assert_string_contains(BrookScene.spade_note(), "Clic gauche")
	assert_string_contains(BrookScene.leaving_note(), "Échap")
	InputHints.profile = InputHints.XBOX
	assert_string_contains(BrookScene.spade_note(), "A : je creuse")
	assert_string_contains(BrookScene.spade_note(), "RB : je la range")
	assert_string_contains(BrookScene.leaving_note(), "B encore une fois")
	InputHints.profile = profile_before
