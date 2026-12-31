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


func _use(thing: StringName, on: StringName) -> void:
	_touch(on)
	assert_true(_mill.bag.visible, "%s asks for something from the bag" % on)
	assert_true(_mill.curiosities.use(thing, _mill.curiosities.of_kind(on)))
	_mill.bag.close()


func _pick_up(kind: StringName) -> void:
	_touch(kind)
	await wait_seconds(MillScene.BENDS_FOR + 0.1)
	assert_true(_mill.bag.visible, "the thing is seen falling into the bag")
	_mill.bag.close()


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
	await _pick_up(&"crank")
	_touch(&"word_3")
	_wait(STEP)
	assert_false(_mill.curiosities.of_kind(&"word_4").is_open, "the cabin is under water")
	_use(&"crank", &"small_gate")
	_wait(LONG_ENOUGH)
	await _pick_up(&"small_gate")
	_touch(&"word_4")
	assert_true(_mill.bank.boat.is_afloat())
	_touch(&"word_5")
	_touch(&"word_6")
	_use(&"crank", &"big_gate")
	_touch(&"brake")
	_touch(&"brake_lever")
	_wait(LONG_ENOUGH)
	assert_true(_mill.works.is_turning())
	assert_eq(_mill.works.basket, MillWorks.BASKET_STUCK_AT, "a gear without its tooth carries nothing")
	_touch(&"well")
	_mill.bank.well._process(LONG_ENOUGH)
	await _pick_up(&"well")
	_use(&"cog", &"gear")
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
	_mill.postman().global_position = MillRelief.on_ground(MillPlan.spot("mailbox"))
	await wait_process_frames(2)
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
	_mill.indoors.set_process(false)
	_mill.indoors.loft.visible = true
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
			standing.transform.origin = Vector3(spot.x, (MillIndoors.floor_at(Vector2(spot.x, spot.z), thing.global_position.y) if MillIndoors.is_indoors(Vector2(spot.x, spot.z)) else MillRelief.walk_height_at(Vector2(spot.x, spot.z))) + 0.9, spot.z)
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
	_touch(&"small_gate")
	assert_true(_mill.works.small_gate_open)
	assert_false(_mill.bag.visible)


func test_the_crank_is_chosen_in_the_bag_stays_on_the_gate_and_is_taken_back_by_hand() -> void:
	var gate: Curiosity = _mill.curiosities.of_kind(&"small_gate")
	_mill.story.note(&"crank")
	_mill.postman().global_position = gate.global_position + Vector3(0.0, 0.0, -0.8)
	gate.touch(_mill.postman())
	_mill.bag.choose(&"crank")
	assert_false(_mill.bag.visible)
	assert_false(_mill.works.small_gate_open)
	assert_eq(_mill.works.crank_on, "small_gate")
	assert_does_not_have(_mill.story.in_the_bag(_mill.works), &"crank")
	_wait(MillWorks.SECONDS_TO_TURN_A_GATE + STEP)
	gate.touch(_mill.postman())
	assert_has(_mill.story.in_the_bag(_mill.works), &"crank")


func test_a_thing_that_fits_nothing_here_stays_in_the_open_bag() -> void:
	_mill.story.note(&"crank")
	_mill.postman().global_position = MillRelief.on_ground(MillPlan.spot("arrival"))
	_mill.open_the_bag()
	_mill.bag.choose(&"crank")
	assert_true(_mill.bag.visible)
	assert_eq(_mill.works.crank_on, "")


func test_louise_recalls_the_crank_left_on_the_other_gate() -> void:
	_mill.story.note(&"crank")
	for text_id: String in ["word_1", "word_2", "word_3", "word_4", "word_5", "word_6", "loft_notebook"]:
		_mill.story.read(text_id)
	_mill.works.small_gate_open = false
	_mill.works.crank_on = "small_gate"
	assert_eq(_mill.story.the_way_on(_mill.works), "go_crank_left")


func test_a_page_that_no_longer_exists_disappears_from_an_older_notebook() -> void:
	_mill.story.from_dict({"read": ["word_1", "bench", "small_gate"], "remarks": ["gone"]})
	assert_eq(_mill.story.already_read, ["word_1"] as Array[String])
	_mill.open_the_notebook()
	assert_true(_mill.page.visible)


func test_the_postman_walks_through_the_open_door_and_comes_back_without_any_veil() -> void:
	var walker: Postman = _mill.postman()
	walker.global_position = MillRelief.on_ground(Vector2(FrontDoor.SILL.x, 0.4))
	await wait_seconds(MillScene.DRAWS_NEAR_IN)
	await _mill.go_in()
	assert_true(MillIndoors.is_indoors(Vector2(walker.global_position.x, walker.global_position.z)))
	assert_eq(_mill._fade.color.a, 0.0)
	assert_true(_mill.is_free() and walker.controlled)
	await _mill.go_out()
	assert_false(MillIndoors.is_indoors(Vector2(walker.global_position.x, walker.global_position.z)))


func test_the_painted_door_leaves_a_real_hole_in_the_house() -> void:
	var house: Node3D = _mill.bank.get_node("House")
	var painted: MeshInstance3D = KitModel.meshes(house)[0]
	var to_mesh: Transform3D = painted.global_transform.affine_inverse()
	var middle: Vector3 = FrontDoor.SILL + Vector3(0.0, FrontDoor.OPENING.y * 0.4, 0.0)
	assert_true(painted.mesh.generate_triangle_mesh().intersect_segment(to_mesh * (middle + Vector3.BACK * 0.3), to_mesh * (middle + Vector3.FORWARD * 0.3)).is_empty())


func test_the_stairs_climb_from_the_kitchen_to_the_loft_and_nobody_changes_floor_elsewhere() -> void:
	assert_eq(MillStairs.floor_at(Vector2(0.0, 1.0), 0.0), 0.0)
	assert_eq(MillStairs.floor_at(Vector2(0.0, 1.0), MillStairs.RISE), MillStairs.RISE)
	var height: float = 0.0
	for i: int in 60:
		var next: float = MillStairs.floor_at(Vector2(lerpf(MillStairs.FOOT, MillStairs.TOP, i / 59.0), -2.2), height)
		assert_between(next, height, height + 0.2)
		height = next
	assert_almost_eq(height, MillStairs.RISE, 0.01)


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


func test_louise_tells_the_way_to_the_next_word_whoever_is_lost() -> void:
	_listen_to_louise()
	assert_true(_mill.story.has_something_to_exclaim(), "once her letter is read she speaks of the first word by herself")
	_mill.story.exclaims()
	for step: Array in [["word_1", "go_word_1"], ["word_2", "go_word_2"], ["word_3", "go_word_3"]]:
		assert_eq(_mill.story.the_way_on(_mill.works), step[1])
		_mill.story.read(step[0])
	assert_eq(_mill.story.the_way_on(_mill.works), "go_crank")
	_mill.story.note(&"crank")
	assert_eq(_mill.story.the_way_on(_mill.works), "go_small_gate")
	_mill.works.small_gate_open = false
	_wait(LONG_ENOUGH)
	for step: Array in [["word_4", "go_word_4"], ["word_5", "go_word_5"], ["word_6", "go_word_6"], ["loft_notebook", "go_loft_notebook"]]:
		assert_eq(_mill.story.the_way_on(_mill.works), step[1])
		_mill.story.read(step[0])
	assert_eq(_mill.story.the_way_on(_mill.works), "go_wheel")


func test_louise_meets_the_postman_at_the_bridge_then_goes_back_to_the_pond_behind_his_back() -> void:
	assert_lt(_mill.louise.position.distance_to(MillRelief.on_ground(MillPlan.bridge.middle)), 7.0)
	_listen_to_louise()
	_mill.postman().global_position = MillRelief.on_ground(Vector2(FrontDoor.SILL.x, 0.4))
	await _mill.go_in()
	assert_eq(_mill.louise.position, MillRelief.on_ground(MillPlan.spot("louise")))


func test_nobody_walks_through_the_bridge_parapets_the_race_or_the_sluice() -> void:
	await wait_physics_frames(2)
	var body: SphereShape3D = SphereShape3D.new()
	body.radius = 0.3
	var standing: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	standing.shape = body
	standing.collision_mask = Solids.WALLS | Solids.FURNITURE
	var space: PhysicsDirectSpaceState3D = _mill.get_node("WorldView/World").find_world_3d().direct_space_state
	for spot: Vector3 in [Vector3(-8.5, 0.6, 11.0), Vector3(-5.5, 0.6, 11.0), Vector3(1.87, 1.0, -6.7), Vector3(13.0, 0.8, -5.5)]:
		standing.transform.origin = spot
		assert_false(space.intersect_shape(standing).is_empty(), str(spot))
	standing.transform.origin = Vector3(-7.0, 1.0, 11.0)
	assert_true(space.intersect_shape(standing).is_empty(), "the bridge itself is open")


func test_every_footbridge_over_the_stream_rests_on_both_banks() -> void:
	for deck: Dictionary in MillPlan.map["footbridges"]:
		if deck.has("stands_on"):
			for end: float in [-1.0, 1.0]:
				var bank: float = MillRelief.height_at(Vector2(deck["at"][0] + end * deck["half_size"][0], deck["at"][1]))
				assert_almost_eq(bank, float(deck["top"]), 0.25)


func test_louise_calls_out_once_when_a_postman_comes_over_the_bridge() -> void:
	_mill._let_louise_exclaim(_mill.louise.position + Vector3(0.0, 0.0, 12.0))
	assert_false(_mill.story.has_met_louise())
	_mill._let_louise_exclaim(_mill.louise.position + Vector3(0.0, 0.0, 3.0))
	assert_true(_mill.story.has_met_louise())
	assert_eq(_mill.story.louise_answers(_mill.works), PackedStringArray(["no_glasses"]))


func test_the_ducks_swim_around_the_boat_and_never_through_it() -> void:
	var boat: RowingBoat = _mill.bank.boat
	boat.position = Vector3(MillPlan.island.x - 2.7, boat.position.y, MillPlan.island.y + 2.5)
	_mill._ducks.auto_advance = false
	for i: int in 180:
		_mill._ducks.advance(1.0 / 60.0)
	for i: int in 60 * 60:
		_mill._ducks.advance(1.0 / 60.0)
		for duck: Critter in _mill._ducks.ducks:
			var beside: Vector3 = boat.to_local(duck.global_position)
			var is_aboard: bool = absf(beside.x) < RowingBoat.BEAM * 0.5 + 0.2 and absf(beside.z) < RowingBoat.LENGTH * 0.5 + 0.2
			if is_aboard:
				fail_test("%s traverse la barque" % duck.name)
				return
	pass_test("chacune a fait le tour")


func test_the_postman_never_drops_from_a_gate_deck_into_the_pit_behind_the_house() -> void:
	var walker: Postman = _mill.postman()
	var gate: Vector2 = MillPlan.spot("big_gate")
	walker.global_position = MillRelief.on_ground(gate + Vector2(0.0, 0.6))
	walker.controlled = false
	walker.walk_direction = Vector3.BACK
	await wait_physics_frames(60)
	assert_gt(walker.global_position.y, 1.5)


func test_whoever_comes_back_once_the_story_is_over_can_stay_as_long_as_they_like() -> void:
	watch_signals(_mill)
	_mill.story.note(&"reply")
	_mill.postman().global_position = MillRelief.on_ground(MillPlan.spot("arrival"))
	await wait_process_frames(3)
	assert_true(_mill.is_free(), "arriver n'est pas repartir")
	_mill.postman().global_position = MillRelief.on_ground(MillPlan.spot("mailbox") + Vector2(0.0, 1.0))
	await wait_process_frames(3)
	_mill.postman().global_position = MillRelief.on_ground(MillPlan.spot("arrival"))
	await wait_process_frames(3)
	assert_false(_mill.is_free(), "repasser le pont ramène au village")


func test_the_rower_always_steps_out_clear_of_the_hull() -> void:
	_mill.works.pond_level = MillWorks.POND_FULL
	await _mill.bank.boat.board(_mill.postman())
	await _mill.bank.boat.leave()
	var ashore: Vector3 = _mill.postman().global_position
	assert_gt(Vector2(ashore.x, ashore.z).distance_to(_mill.bank.boat._spot()), RowingBoat.LENGTH * 0.5 + 0.2)
	assert_almost_eq(ashore.y, MillRelief.walk_height_at(Vector2(ashore.x, ashore.z)), 0.01)


func test_the_letter_passes_from_the_postman_to_louise_even_when_nobody_presses_a_button() -> void:
	await wait_process_frames(2)
	assert_true(_mill._letter.visible)
	assert_false(_mill.louise.letter.visible)
	_mill.story.note(&"greeted")
	_mill.postman().global_position = _mill.louise.position + Vector3(0.0, 0.0, 1.2)
	_mill._let_louise_reach_for_the_letter(_mill.postman().global_position, MillScene.LOUISE_WAITS_FOR_THE_LETTER + 0.1)
	_mill._hold_the_letters()
	assert_true(_mill.story.has(&"letter_given"))
	assert_false(_mill._letter.visible)
	assert_true(_mill.louise.letter.visible)


func test_nobody_sinks_into_the_race_wall_from_the_bank_above_it() -> void:
	await wait_process_frames(2)
	var walker: Postman = _mill.postman()
	walker.controlled = false
	for bank_spot: Vector2 in [Vector2(1.8, -8.6), Vector2(1.72, -8.6), Vector2(2.2, -6.5), Vector2(2.1, -6.3)]:
		walker.global_position = MillRelief.on_ground(bank_spot)
		walker.walk_direction = Vector3.RIGHT
		await wait_physics_frames(75)
		assert_gt(walker.global_position.x, 3.0, "sort du mur depuis %s" % bank_spot)


func test_louise_has_a_recording_and_a_mood_for_everything_she_says_so_no_machine_ever_speaks_for_her() -> void:
	for line: String in MillStory.acted:
		assert_true(ResourceLoader.exists(Louise.RECORDINGS % line), line)
		assert_has(Louise.MOODS, MillStory.acted[line]["mood"], line)
	_mill.louise.say(["surprise"])
	assert_true(_mill.louise.is_talking())
	assert_eq(Speech.last_mode, "cache")


func test_louise_strolls_beside_the_pond_on_dry_and_open_ground() -> void:
	await wait_physics_frames(2)
	var body: SphereShape3D = SphereShape3D.new()
	body.radius = 0.25
	var passing: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	passing.shape = body
	passing.collision_mask = Solids.WALLS | Solids.FURNITURE
	var space: PhysicsDirectSpaceState3D = _mill.get_node("WorldView/World").find_world_3d().direct_space_state
	_mill.works.pond_level = MillWorks.POND_FULL
	for i: int in Louise.HAUNTS.size():
		for share: int in 11:
			var spot: Vector2 = Louise.HAUNTS[i].lerp(Louise.HAUNTS[(i + 1) % Louise.HAUNTS.size()], share / 10.0)
			passing.transform.origin = MillRelief.on_ground(spot, 0.8)
			assert_true(space.intersect_shape(passing).is_empty(), "solid at %s" % spot)
			assert_eq(_mill.bank.waters.depth_at(spot), 0.0, "water at %s" % spot)


func test_louise_leaves_her_place_only_when_nobody_is_beside_her() -> void:
	_mill.set_process(false)
	_mill.story.note(&"letter_given")
	_mill._send_louise_to_the_pond()
	var before: Vector3 = _mill.louise.position
	for i: int in 200:
		_mill.louise.live_beside(before + Vector3(1.5, 0.0, 0.0), STEP)
	assert_eq(_mill.louise.position, before)
	for i: int in 200:
		_mill.louise.live_beside(before + Vector3(30.0, 0.0, 0.0), STEP)
	assert_ne(_mill.louise.position, before)


func test_a_mill_painted_on_the_title_lives_but_answers_nobody_until_it_wakes() -> void:
	var painted: MillScene = MILL.instantiate() as MillScene
	painted.save_dir = ""
	painted.waits_on_the_title = true
	add_child_autofree(painted)
	await wait_physics_frames(3)
	assert_false(painted.postman().controlled)
	painted._unhandled_input(_action(&"map"))
	assert_false(painted.bag.visible)
	var far: float = painted.view().get_camera_3d().global_position.distance_to(painted.postman().global_position)
	painted.wake()
	assert_true(painted.postman().controlled)
	await wait_seconds(MillScene.DRAWS_NEAR_IN + 1.0)
	assert_lt(painted.view().get_camera_3d().global_position.distance_to(painted.postman().global_position), far * 0.7)


static func _action(name: StringName) -> InputEventAction:
	var event: InputEventAction = InputEventAction.new()
	event.action = name
	event.pressed = true
	return event


func test_the_stairs_lead_up_and_down_even_when_one_walks_askew() -> void:
	var walker: Postman = _mill.postman()
	walker.controlled = false
	var foot: Vector3 = MillIndoors.KITCHEN_AT + Vector3(MillStairs.FOOT - 0.4, 0.0, -2.28)
	for askew: float in [0.3, 0.0, -0.5]:
		walker.global_position = foot
		walker.walk_direction = Vector3(1.0, 0.0, askew).normalized()
		await wait_physics_frames(150)
		assert_almost_eq(walker.global_position.y, MillStairs.RISE, 0.05, "askew %s" % askew)
		walker.walk_direction = Vector3(0.0, 0.0, -1.0)
		await wait_physics_frames(80)
		walker.walk_direction = Vector3(-1.0, 0.0, -absf(askew)).normalized()
		await wait_physics_frames(200)
		assert_almost_eq(walker.global_position.y, 0.0, 0.05, "askew %s" % askew)


func test_a_child_finds_room_between_the_hearth_and_the_stairs() -> void:
	var walker: Postman = _mill.postman()
	walker.controlled = false
	for from: float in [-1.0, -0.75, -0.5]:
		walker.global_position = MillIndoors.KITCHEN_AT + Vector3(from, 0.0, -0.9)
		walker.walk_direction = Vector3.FORWARD
		await wait_physics_frames(90)
		assert_lt(walker.global_position.z, -2.1, "from %s" % from)
		walker.walk_direction = Vector3.RIGHT
		await wait_physics_frames(150)
		assert_almost_eq(walker.global_position.y, MillStairs.RISE, 0.05, "from %s" % from)


func test_the_landing_opens_onto_the_whole_loft() -> void:
	var walker: Postman = _mill.postman()
	walker.controlled = false
	walker.global_position = MillIndoors.LOFT_AT + Vector3(2.7, 0.0, -2.2)
	for way: Vector3 in [Vector3(0.0, 0.0, 1.0), Vector3(-1.0, 0.0, 0.6), Vector3(-1.0, 0.0, 0.0)]:
		walker.walk_direction = way.normalized()
		await wait_physics_frames(60)
	assert_lt(walker.global_position.x - MillIndoors.LOFT_AT.x, 1.0)
	assert_almost_eq(walker.global_position.y, MillStairs.RISE, 0.05)


func test_nothing_narrows_the_way_from_the_landing_to_the_loft() -> void:
	var walker: Postman = _mill.postman()
	walker.controlled = false
	for from: float in [2.5, 2.7, 2.9]:
		walker.global_position = MillIndoors.LOFT_AT + Vector3(from, 0.0, -2.0)
		walker.walk_direction = Vector3(-0.35, 0.0, 1.0).normalized()
		await wait_physics_frames(110)
		assert_gt(walker.global_position.z, -0.9, "from %s" % from)
