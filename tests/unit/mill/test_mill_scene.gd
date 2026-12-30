extends GutTest

const MILL: PackedScene = preload("res://scenes/mill/mill.tscn")
const LONG_ENOUGH: float = 60.0
const STEP: float = 0.1

var _mill: MillScene


func before_each() -> void:
	_mill = MILL.instantiate() as MillScene
	_mill.save_dir = ""
	add_child_autofree(_mill)


func _touch(kind: StringName) -> void:
	var thing: Curiosity = _mill.curiosities.of_kind(kind)
	assert_true(thing.is_open, "%s can be reached" % kind)
	thing.touch(_mill.postman())
	_mill.page.close()


func _touch_twice(kind: StringName) -> void:
	_touch(kind)
	_touch(kind)


func _wait(seconds: float) -> void:
	for i: int in roundi(seconds / STEP):
		_mill.works.advance(STEP)
	_mill.curiosities._process(0.0)


func _listen_to_louise() -> void:
	_mill.talk_to_louise()
	if _mill._after_her_words.is_valid():
		_mill._hear_the_end()
	_mill.page.close()


func test_the_whole_story_can_be_played_from_the_first_word_to_the_last_letter() -> void:
	_listen_to_louise()
	assert_has(_mill.story.already_read, "noe_letter")
	_touch(&"word_1")
	_touch(&"word_2")
	_touch(&"crank")
	_touch(&"word_3")
	_wait(STEP)
	assert_false(_mill.curiosities.of_kind(&"word_4").is_open, "the cabin is under water")
	_touch_twice(&"small_gate")
	_wait(LONG_ENOUGH)
	_touch(&"word_4")
	assert_true(_mill.bank.boat.is_afloat())
	_touch(&"word_5")
	_touch(&"word_6")
	_touch_twice(&"big_gate")
	_touch_twice(&"brake")
	_wait(LONG_ENOUGH)
	assert_true(_mill.works.is_turning())
	assert_eq(_mill.works.basket, MillWorks.BASKET_STUCK_AT, "a gear without its tooth carries nothing")
	_touch(&"well")
	_mill.bank.well._process(LONG_ENOUGH)
	_touch(&"well")
	_touch_twice(&"gear")
	for i: int in 600:
		_wait(STEP)
		if _mill.indoors.loft.lift.is_here():
			break
	_touch(&"loft_basket")
	assert_has(_mill.story.already_read, "last_word")
	_listen_to_louise()
	assert_true(_mill.story.has(&"last_word_given"))
	_listen_to_louise()
	assert_has(_mill.story.already_read, "louise_letter")
	watch_signals(_mill)
	_mill.postman().global_position = Vector3(-7.0, 0.0, MillScene.BEYOND_THE_BRIDGE + 0.5)
	await wait_seconds(2.5 + MillScene.FAR_BELL_SECONDS + 0.8)
	assert_signal_emitted(_mill, "left")
	assert_has(Sound.played, &"far_bell", "someone far down the river answers")


func test_every_written_thing_can_be_read_somewhere() -> void:
	var given_by_louise: Array[String] = ["noe_letter", "louise_letter", "last_word", "basket"]
	for text_id: String in MillStory.texts:
		var is_placed: bool = _mill.curiosities.all.any(func(thing: Curiosity) -> bool: return thing.kind == StringName(text_id))
		assert_true(is_placed or text_id in given_by_louise, text_id)


func test_every_page_fits_on_the_screen() -> void:
	for text_id: String in MillStory.texts:
		var pages: Array[Dictionary] = MillStory.pages_of(text_id)
		for i: int in pages.size():
			_mill.page.open(pages, i)
			await wait_process_frames(2)
			assert_lt(_mill.page.sheet_size().y, 960.0, "%s, page %d" % [text_id, i + 1])
	_mill.page.close()


func test_nothing_lies_out_of_the_arms_reach_of_a_walker() -> void:
	_mill.set_process(false)
	_mill.indoors.visible = true
	for thing: Curiosity in _mill.curiosities.all:
		if thing.kind in [&"tree", &"flowers", &"frogs"]:
			continue
		assert_true(await _somebody_can_stand_near(thing), String(thing.kind))


func _somebody_can_stand_near(thing: Curiosity) -> bool:
	await wait_physics_frames(1)
	var body: CapsuleShape3D = CapsuleShape3D.new()
	body.radius = 0.3
	body.height = 1.2
	var standing: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	standing.shape = body
	standing.collision_mask = Solids.WALLS | Solids.FURNITURE
	for reach: float in [0.0, 0.4, 0.8, 1.2, 1.6, 2.0, 2.4, 2.8]:
		for i: int in 16:
			var spot: Vector3 = thing.global_position + Vector3(reach, 0.0, 0.0).rotated(Vector3.UP, TAU * i / 16)
			standing.transform.origin = Vector3(spot.x, _mill.postman().walk_height.call(Vector2(spot.x, spot.z)) + 0.9, spot.z)
			if Curiosity.nearest(_mill.curiosities.all, spot) == thing and _mill.get_node("WorldView/World").find_world_3d().direct_space_state.intersect_shape(standing).is_empty():
				return true
	return not thing.is_open


func test_a_closed_notebook_reopens_on_the_last_thing_read_and_keeps_the_order() -> void:
	_touch(&"word_1")
	_touch(&"for_sale")
	_mill.open_the_notebook()
	assert_eq(_mill.page.pages[0]["words"], MillStory.pages_of("word_1")[0]["words"])
	assert_eq(_mill.page.pages[_mill.page.at]["words"], MillStory.pages_of("for_sale")[0]["words"])


func test_the_gates_only_knock_without_the_crank() -> void:
	_touch_twice(&"small_gate")
	assert_true(_mill.works.small_gate_open)


func test_the_island_is_a_wall_of_stones_as_long_as_the_boat_lies_on_the_mud() -> void:
	_mill.bank.let_nobody_climb_the_dry_island(Vector3.ZERO)
	assert_eq(_mill.bank._around_the_island.collision_layer, Solids.FURNITURE)
	_mill.works.small_gate_open = false
	_wait(LONG_ENOUGH)
	_mill.bank.let_nobody_climb_the_dry_island(Vector3.ZERO)
	assert_eq(_mill.bank._around_the_island.collision_layer, 0)


func test_what_was_done_is_found_again_after_leaving() -> void:
	_mill.save_dir = "user://test_mill"
	_touch(&"word_2")
	_touch(&"crank")
	var again: MillScene = MILL.instantiate() as MillScene
	again.save_dir = "user://test_mill"
	add_child_autofree(again)
	assert_true(again.story.has(&"crank"))
	assert_eq(again.story.already_read, _mill.story.already_read)
	DirAccess.remove_absolute("user://test_mill/mill.json")


func test_the_day_grows_late_as_the_words_are_found() -> void:
	var daylight: MillDaylight = _mill.get_node("WorldView/World/Daylight")
	assert_eq(daylight.hour_of_the_story(), 0.0)
	_mill.story.read("word_1")
	assert_between(daylight.hour_of_the_story(), 0.01, MillDaylight.AFTERNOON)
	_mill.story.note(&"last_word")
	assert_eq(daylight.hour_of_the_story(), 1.0)
