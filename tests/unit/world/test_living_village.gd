extends GutTest
## #363 : un village vivant. Au moins cinq petites choses vivantes se voient pendant une tournée ; au moins
## trois coins réagissent quand le facteur s'approche et appuie sur `interact`, avec une phrase drôle lue à voix
## haute ; rien ne bloque la marche ni ne met de pression.

const ROUND: PackedScene = preload("res://scenes/main/round.tscn")
const STEP: float = 1.0 / 30.0
const LIVING_THINGS: Array[String] = ["Life/Flag", "Life/WashingLine", "Life/Ducks", "Villager", "Flock", "Pompon"]
const SPOTS: Array[StringName] = [&"pompon", &"fountain", &"bell_post", &"ducks"]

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


func _stand_at(spot: StringName) -> void:
	var at: Vector3 = Vector3(-4.0, 0.0, 12.0)
	match spot:
		&"fountain":
			at = SquareScenery.FOUNTAIN_POSITION + Vector3(0.0, 0.0, 2.0)
		&"bell_post":
			at = VillageLife.BELL_POSITION + Vector3(0.0, 0.0, 1.2)
		&"ducks":
			at = VillageLife.DUCKS_SPOT
		&"pompon":
			round_scene.pompon().global_position = Vector3(-4.0, 0.0, 12.0)
			at = round_scene.pompon().global_position + Vector3(0.5, 0.0, 0.0)
	postman.global_position = at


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


func test_ducks_swim_along_the_river() -> void:
	var ducks: PondDucks = autofree(PondDucks.new())
	ducks.auto_advance = false
	add_child(ducks)
	var before: float = ducks.ducks[0].position.z
	ducks.advance(3.0)
	assert_ne(ducks.ducks[0].position.z, before)
	assert_between(ducks.ducks[0].position.z, 0.0, PondDucks.COURSE_LENGTH)


func test_the_birds_of_the_square_still_take_off_when_the_postman_comes() -> void:
	var flock: BirdFlock = world.get_node("Flock") as BirdFlock
	flock.auto_step = false
	var bird: Bird = flock.birds[0]
	postman.global_position = bird.global_position + Vector3(0.5, 0.0, 0.0)
	flock.set_postman(postman)
	flock.step(STEP)
	assert_eq(bird.state, Bird.State.FLYING)


func test_four_spots_react_to_interact_with_a_line_that_is_spoken() -> void:
	assert_gte(SPOTS.size(), 3)
	for spot: StringName in SPOTS:
		spoken.clear()
		_stand_at(spot)
		assert_eq(round_scene.spot_near_postman(), spot, "près de %s" % spot)
		_press_interact()
		var line: String = round_scene.spot_line(spot)
		assert_ne(line, "", "une phrase pour %s" % spot)
		assert_eq(spoken, [line], "%s est dit à voix haute" % spot)
		assert_eq(round_scene.bubble_text(), line, "et écrit sur l'étiquette nette")


func test_each_spot_makes_its_own_sound_and_its_own_movement() -> void:
	var sound: Node = get_node("/root/Sound")
	_stand_at(&"fountain")
	_press_interact()
	assert_true(_life().splash.is_splashing())
	assert_has(sound.played, &"splash")
	_stand_at(&"bell_post")
	_press_interact()
	assert_true(_life().bell_post.is_ringing())
	assert_has(sound.played, &"bell_post")
	_stand_at(&"ducks")
	_press_interact()
	assert_true(_life().ducks.is_hopping())
	assert_has(sound.played, &"quack")
	_stand_at(&"pompon")
	_press_interact()
	assert_true(round_scene.pompon().is_purring())
	assert_has(sound.played, &"purr")


func test_nothing_reacts_far_from_every_spot() -> void:
	_stand_at(&"")
	assert_eq(round_scene.spot_near_postman(), &"")
	_press_interact()
	assert_eq(spoken, [])


func test_the_line_goes_away_when_the_postman_walks_off() -> void:
	_stand_at(&"fountain")
	_press_interact()
	assert_true(round_scene._bubble.visible)
	_stand_at(&"")
	await wait_physics_frames(2)
	assert_false(round_scene._bubble.visible)


func test_the_spot_lines_are_in_the_voice_list() -> void:
	var texts: PackedStringArray = RoundTexts.round_texts({"words": []})
	for spot: StringName in SPOTS:
		for clip: String in Speech.split_clips(round_scene.spot_line(spot)):
			assert_has(Array(texts), clip, "le clip « %s » a sa voix" % clip)


func test_the_lines_are_short_and_never_a_failure_or_a_countdown() -> void:
	for spot: StringName in SPOTS:
		var line: String = round_scene.spot_line(spot)
		assert_lt(line.split(" ", false).size(), 12, "courte : %s" % line)
		for banned: String in ["perdu", "raté", "erreur", "temps", "vite"]:
			assert_false(line.to_lower().contains(banned), "%s ne met pas la pression" % spot)


func test_nothing_alive_blocks_the_postman() -> void:
	for node: Node in _life().find_children("*", "CollisionObject3D", true, false):
		fail_test("la vie ne doit rien bloquer : %s" % node.name)
	assert_eq(_life().find_children("*", "CollisionShape3D", true, false).size(), 0)
