extends GutTest

const ROUND: PackedScene = preload("res://scenes/main/round.tscn")
const STEP: float = 1.0 / 30.0
const LIVING_THINGS: Array[String] = ["Life/Flag", "Life/WashingLine", "Life/Ducks", "Villager", "Flock", "Pompon"]
const FAR_FROM_EVERYTHING: Vector3 = Vector3(40.0, 0.0, -29.0)
const EVERY_KIND: Array[StringName] = [
	&"bench", &"lantern", &"stall", &"door", &"vegetables", &"mailbox", &"parcel", &"fountain", &"bell_post", &"washing_line",
	&"tree", &"apple_tree", &"flowers", &"lavender", &"duck", &"hen", &"snail", &"frogs", &"passer_by", &"resident", &"pompon",
	&"map_board", &"album", &"sign",
]
const ANSWERS_WITH_WORDS: Array[StringName] = [&"passer_by", &"resident", &"map_board", &"album", &"sign", &"bench"]

var round_scene: RoundScene
var world: Node3D
var postman: Postman
var spoken: Array[String] = []


func before_each() -> void:
	spoken.clear()
	round_scene = ROUND.instantiate() as RoundScene
	round_scene.autostart = false
	round_scene.speaker = func(text: String) -> void: spoken.append(text)
	round_scene.wait_for_speech = false
	add_child_autofree(round_scene)
	world = round_scene.get_node("Village/WorldView/World/PostOfficeSquare") as Node3D
	postman = world.get_node("Postman") as Postman
	postman.controlled = false
	round_scene.phase = RoundScene.Phase.FREE
	await wait_physics_frames(2)
	get_node("/root/Sound").played.clear()


func _life() -> VillageLife:
	return world.get_node("Life") as VillageLife


func _stand_by(kind: StringName) -> Curiosity:
	var curiosity: Curiosity = round_scene.curiosities().of_kind(kind)[0]
	postman.global_position = curiosity.global_position * Vector3(1.0, 0.0, 1.0)
	return curiosity


func _press_interact() -> void:
	var press: InputEventAction = InputEventAction.new()
	press.action = &"interact"
	press.pressed = true
	round_scene._unhandled_input(press)


func test_at_least_five_living_things_are_in_the_village() -> void:
	assert_gt(_life().smokes.size(), 0, "de la fumée sort des cheminées")
	for path: String in LIVING_THINGS:
		assert_not_null(world.get_node_or_null(path), path)
	assert_gte(LIVING_THINGS.size() + 1, 5, "six choses nommées ici, plus la fumée")


func test_every_hero_house_has_a_chimney_smoking() -> void:
	var houses: int = 0
	for node: Node in world.find_children("*", "", true, false):
		if node is HeroBuilding:
			houses += 1
	assert_eq(_life().smokes.size(), houses)


func test_smoke_rises_grows_and_fades() -> void:
	var smoke: ChimneySmoke = autofree(ChimneySmoke.new())
	smoke.auto_advance = false
	add_child(smoke)
	var puff: MeshInstance3D = smoke.puffs[0]
	var first_height: float = puff.position.y
	smoke.advance(ChimneySmoke.PERIOD * 0.4)
	assert_gt(puff.position.y, first_height, "elle monte")
	var middle_size: float = puff.scale.x
	var middle_opacity: float = (puff.material_override as StandardMaterial3D).albedo_color.a
	smoke.advance(ChimneySmoke.PERIOD * 0.4)
	assert_gt(puff.scale.x, middle_size, "elle grossit")
	assert_lt((puff.material_override as StandardMaterial3D).albedo_color.a, middle_opacity, "elle s'efface")


func test_flag_and_washing_move_in_the_wind() -> void:
	var flag: WindFlag = autofree(WindFlag.new())
	flag.auto_advance = false
	add_child(flag)
	var washing: WashingLine = autofree(WashingLine.new())
	washing.auto_advance = false
	add_child(washing)
	var flag_before: float = flag.cloth.rotation.y
	var cloth_before: float = washing.cloths[1].rotation.z
	flag.advance(0.7)
	washing.advance(0.7)
	assert_ne(flag.cloth.rotation.y, flag_before)
	assert_ne(washing.cloths[1].rotation.z, cloth_before)


func test_ducks_swim_around_the_pond() -> void:
	var ducks: PondDucks = autofree(PondDucks.new())
	ducks.auto_advance = false
	add_child(ducks)
	var before: float = ducks.ducks[0].position.z
	ducks.advance(3.0)
	assert_ne(ducks.ducks[0].position.z, before)
	assert_lte(absf(ducks.ducks[0].position.z), PondDucks.LARGEST_ROUND.y)


func test_the_birds_of_the_square_still_take_off_when_the_postman_comes() -> void:
	var flock: BirdFlock = world.get_node("Flock") as BirdFlock
	flock.auto_step = false
	var bird: Bird = flock.birds[0]
	postman.global_position = bird.global_position + Vector3(0.5, 0.0, 0.0)
	flock.set_postman(postman)
	flock.step(STEP)
	assert_eq(bird.state, Bird.State.FLYING)


func test_everything_the_child_sees_can_be_touched() -> void:
	for kind: StringName in EVERY_KIND:
		var found: Array[Curiosity] = round_scene.curiosities().of_kind(kind)
		assert_gt(found.size(), 0, "%s se touche" % kind)


func test_everything_is_within_reach_in_spite_of_its_collisions() -> void:
	var space: PhysicsDirectSpaceState3D = postman.get_world_3d().direct_space_state
	var body: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	var capsule: CapsuleShape3D = CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.5
	body.shape = capsule
	body.collision_mask = Solids.WALLS | Solids.FURNITURE
	body.exclude = [postman.get_rid()]
	for curiosity: Curiosity in round_scene.curiosities().all:
		var ground: Vector3 = curiosity.global_position * Vector3(1.0, 0.0, 1.0)
		var reached: bool = false
		for turn: int in 16:
			body.transform.origin = ground + Vector3.BACK.rotated(Vector3.UP, TAU * turn / 16.0) * curiosity.reach * 0.95 + Vector3.UP * 0.85
			reached = reached or space.intersect_shape(body, 1).is_empty()
		assert_true(reached, "%s en %s : une place où se tenir" % [curiosity.kind, ground])


func test_the_village_shows_and_never_comments_what_the_child_does() -> void:
	for kind: StringName in EVERY_KIND:
		if kind in ANSWERS_WITH_WORDS:
			continue
		_stand_by(kind)
		round_scene.at_hand().touch(postman)
		assert_eq(round_scene.bubble_text(), "", "%s ne parle pas" % kind)
	assert_eq(spoken, [], "la voix se tait")


func test_a_person_answers_when_spoken_to() -> void:
	_stand_by(&"passer_by")
	_press_interact()
	assert_eq(spoken.size(), 1)
	assert_eq(round_scene.bubble_text(), spoken[0], "et sa phrase est écrite")


func test_a_sign_is_read_aloud_without_being_written_twice() -> void:
	_stand_by(&"sign")
	_press_interact()
	assert_eq(spoken.size(), 1)
	assert_eq(round_scene.bubble_text(), "", "le panneau est déjà écrit")


func test_a_lamp_lights_up_without_a_sound() -> void:
	var lantern: Curiosity = _stand_by(&"lantern")
	lantern.touch(postman)
	assert_true((lantern.get_node("Lantern") as Node3D).visible)
	lantern.touch(postman)
	assert_false((lantern.get_node("Lantern") as Node3D).visible)
	assert_eq(get_node("/root/Sound").played, [], "ni bip")
	assert_eq(spoken, [], "ni voix")


func test_a_snail_tucks_into_its_shell_and_comes_back_out() -> void:
	var snail: Critter = _stand_by(&"snail").get_parent() as Critter
	snail.tuck_in()
	snail.advance(0.2)
	assert_true(snail.is_tucked_in())
	snail.advance(Critter.TUCKED_SECONDS)
	assert_false(snail.is_tucked_in())


func test_the_postman_looks_at_what_he_can_touch_instead_of_a_button_reminder() -> void:
	postman.controlled = true
	postman.global_position = round_scene.curiosities().of_kind(&"map_board")[0].global_position * Vector3(1.0, 0.0, 1.0) + Vector3(0.9, 0.0, 0.9)
	postman.character().face_at_once(Vector3.LEFT)
	await wait_physics_frames(40)
	var head: HeadTurn = postman.character().skeleton().get_node("HeadTurn") as HeadTurn
	assert_gt(absf(head.angle()), 0.2, "sa tête se tourne vers la chose")
	assert_null(round_scene.find_child("Prompt", true, false), "aucune aide de bouton à l'écran")


func test_each_thing_moves_or_makes_its_own_sound() -> void:
	var sound: Node = get_node("/root/Sound")
	_stand_by(&"fountain")
	_press_interact()
	assert_true(_life().splash.is_splashing())
	assert_has(sound.played, &"splash")
	_stand_by(&"bell_post")
	_press_interact()
	assert_true(_life().bell_post.is_ringing())
	assert_has(sound.played, &"bell_post")


func test_pompon_purrs_when_nothing_else_is_near() -> void:
	round_scene.pompon().global_position = FAR_FROM_EVERYTHING
	postman.global_position = FAR_FROM_EVERYTHING + Vector3(0.5, 0.0, 0.0)
	assert_eq(round_scene.at_hand().kind, &"pompon")
	_press_interact()
	assert_true(round_scene.pompon().is_purring())


func test_nothing_reacts_far_from_everything() -> void:
	postman.global_position = FAR_FROM_EVERYTHING
	assert_null(round_scene.at_hand())
	_press_interact()
	assert_eq(spoken, [])


func test_the_answer_goes_away_when_the_postman_walks_off() -> void:
	_stand_by(&"passer_by")
	_press_interact()
	assert_ne(round_scene.bubble_text(), "")
	postman.global_position = FAR_FROM_EVERYTHING
	await wait_physics_frames(2)
	assert_eq(round_scene.bubble_text(), "")


func test_the_postman_sits_on_a_bench_and_the_same_button_gets_him_up() -> void:
	postman.controlled = true
	_stand_by(&"bench")
	_press_interact()
	await wait_physics_frames(2)
	assert_true(postman.seated)
	_press_interact()
	assert_false(postman.seated)


func test_a_swimmer_has_his_body_in_the_water_and_leaves_rings_behind_him() -> void:
	var pond: Vector2 = VillagePlan.pond.get_center()
	postman.controlled = false
	postman.global_position = Vector3(pond.x, VillageRelief.POND_LEVEL, pond.y)
	var rings: Array[Vector3] = []
	postman.rippled.connect(func(spot: Vector3) -> void: rings.append(spot))
	postman.walk_direction = Vector3.RIGHT
	await wait_physics_frames(40)
	assert_true(postman.swimming)
	assert_lt(postman.global_position.y, VillageRelief.POND_LEVEL - 0.3, "il nage dans l'eau, pas dessus")
	assert_gt(rings.size(), 0)
	postman.walk_direction = Vector3.ZERO
	await wait_physics_frames(60)
	assert_lt(postman.global_position.y, VillageRelief.POND_LEVEL - 0.8, "à l'arrêt, seules la tête et les épaules dépassent")


func test_the_postman_swims_in_the_river_and_walks_out_on_the_bank() -> void:
	var midstream: Vector2 = VillagePlan.river.nearest_middle(Vector2(24.0, 12.0))
	postman.global_position = Vector3(midstream.x, 0.0, midstream.y)
	await wait_physics_frames(3)
	assert_true(postman.swimming)
	assert_has(get_node("/root/Sound").played, &"splash")
	postman.global_position = Vector3(midstream.x - 6.0, 0.0, midstream.y)
	await wait_physics_frames(3)
	assert_false(postman.swimming)


func test_every_line_of_the_passer_by_has_its_voice() -> void:
	var texts: Array = Array(RoundTexts.round_texts({"words": []}))
	for line: String in round_scene.lines["passer_by"]:
		for clip: String in Speech.split_clips(line):
			assert_has(texts, clip, "le clip « %s » a sa voix" % clip)


func test_furniture_stops_the_postman_like_a_real_thing() -> void:
	var fountain: Vector3 = SquareScenery.FOUNTAIN_POSITION
	postman.global_position = fountain + Vector3(0.0, 0.0, 4.0)
	postman.walk_direction = Vector3.FORWARD
	await wait_physics_frames(180)
	postman.walk_direction = Vector3.ZERO
	assert_gt(postman.global_position.z, fountain.z, "on ne traverse pas la fontaine")
