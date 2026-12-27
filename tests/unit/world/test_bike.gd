extends GutTest
## #306 : après la 3e tournée, Léon donne un vélo et présente sa sonnette (le nom du bouton, lu à voix
## haute, une seule fois). À vélo le facteur va deux fois plus vite, la sonnette tinte, et il descend
## devant une porte pour livrer. Le vélo est peint comme le village.

const SCENE: PackedScene = preload("res://scenes/main/round.tscn")
const POSTMAN: PackedScene = preload("res://scenes/player/postman.tscn")
const DIRECTOR := preload("res://scripts/core/session_director.gd")
const WORD_BANK := preload("res://scripts/core/word_bank.gd")
const PROGRESS := preload("res://scripts/core/progress.gd")
const GAME_STATE := preload("res://scripts/core/game_state.gd")
const WEEK_PATH: String = "res://tests/fixtures/week_ce2.json"
const LEON: String = "leon_pecheur"
const GIFT_ROUND: int = 3

var round_scene: RoundScene
var state: Node
var director: Node
var save_dir: String = ""
var spoken: Array[String] = []


func before_each() -> void:
	save_dir = ProjectSettings.globalize_path("res://.godot/test_saves/bike_%d" % Time.get_ticks_usec())
	var bank: Node = autofree(WORD_BANK.new())
	bank.load_file(WEEK_PATH)
	var progress: Node = autofree(PROGRESS.new())
	state = autofree(GAME_STATE.new())
	state.save_dir = save_dir
	state.progress = progress
	director = autofree(DIRECTOR.new())
	director.word_bank = bank
	director.progress = progress
	director.game_state = state
	spoken.clear()
	get_node("/root/Sound").played.clear()


func after_each() -> void:
	if DirAccess.dir_exists_absolute(save_dir):
		for f: String in DirAccess.get_files_at(save_dir):
			DirAccess.remove_absolute(save_dir.path_join(f))
	DirAccess.remove_absolute(save_dir)


func _play_rounds(count: int) -> void:
	for i: int in count:
		var plan := SessionPlan.new()
		plan.date = "2026-12-%02d" % (i + 1)
		state.finish_round(plan, "2026-W52", [], 600.0, 0.0)


func _started_round_after(rounds: int) -> RoundScene:
	_play_rounds(rounds)
	round_scene = SCENE.instantiate() as RoundScene
	round_scene.autostart = false
	round_scene.director = director
	round_scene.speaker = func(text: String) -> void: spoken.append(text)
	round_scene.wait_for_speech = false
	add_child_autofree(round_scene)
	await wait_physics_frames(2)
	round_scene.start(1)
	return round_scene


func _round_after(rounds: int) -> RoundScene:
	await _started_round_after(rounds)
	round_scene._set_phase(RoundScene.Phase.FREE)
	round_scene.postman().controlled = true
	return round_scene


func _meet_leon(scene: RoundScene) -> void:
	scene.postman().global_position = scene.villager(LEON).global_position + Vector3(1.0, 0, 0)
	await wait_physics_frames(2)


func _press(action: StringName) -> InputEventAction:
	var press := InputEventAction.new()
	press.action = action
	press.pressed = true
	return press


func _ridden_distance(on_bike: bool) -> float:
	var postman: Postman = POSTMAN.instantiate() as Postman
	postman.controlled = false
	postman.walk_direction = Vector3(1, 0, 0)
	postman.on_bike = on_bike
	add_child_autofree(postman)
	await wait_physics_frames(30)
	return postman.global_position.x


func test_after_the_third_round_he_gives_the_bike_and_names_the_bell_button_aloud() -> void:
	var scene: RoundScene = await _round_after(GIFT_ROUND)
	assert_false(scene.postman().on_bike, "pas de vélo avant le cadeau")
	spoken.clear()
	await _meet_leon(scene)
	var gift: String = scene.bike_gift_line()
	assert_string_contains(gift, "vélo")
	assert_string_contains(gift, InputHints.glyph_for(InputHints.KEYBOARD, &"bell"))
	assert_false(gift.contains("{"), "aucun repère laissé")
	assert_eq(scene.bubble_text(), gift)
	assert_eq(spoken, [gift] as Array[String], "dit à voix haute")
	assert_true(state.bike_given)
	assert_true(scene.postman().on_bike, "il enfourche son vélo")


func test_the_bell_button_is_named_for_the_pad_in_hand() -> void:
	var scene: RoundScene = await _round_after(GIFT_ROUND)
	var hints: Node = get_node("/root/InputHints")
	var before: StringName = hints.profile
	for device: StringName in [InputHints.XBOX, InputHints.SWITCH_PRO, InputHints.DUALSENSE, InputHints.KEYBOARD]:
		hints.profile = device
		assert_string_contains(scene.bike_gift_line(), InputHints.glyph_for(device, &"bell"), String(device))
	hints.profile = before


func test_he_has_nothing_to_give_before_the_third_round() -> void:
	var scene: RoundScene = await _round_after(GIFT_ROUND - 1)
	await _meet_leon(scene)
	assert_false(state.bike_given)
	assert_false(scene.postman().on_bike)
	assert_eq(scene.bubble_text(), scene.villager_line(LEON))


func test_the_gift_is_made_once_and_the_bike_is_kept() -> void:
	var scene: RoundScene = await _round_after(GIFT_ROUND)
	await _meet_leon(scene)
	assert_eq(scene.talk_to(LEON), scene.villager_line(LEON), "la seconde fois, il redit son bonjour")
	var relaunched: Node = autofree(GAME_STATE.new())
	relaunched.save_dir = save_dir
	relaunched.progress = autofree(PROGRESS.new())
	relaunched.load_all()
	assert_true(relaunched.bike_given, "gardé dans le profil")
	assert_false(relaunched.bike_due(LEON))


func test_a_new_round_starts_on_the_bike_and_he_gets_off_at_the_door() -> void:
	state.give_bike()
	var scene: RoundScene = await _started_round_after(GIFT_ROUND)
	assert_eq(scene.phase, RoundScene.Phase.EXERCISE, "parti devant la porte du bureau de poste, il descend pour le tri")
	assert_false(scene.postman().on_bike)
	scene.exercise.queue_free()
	scene.postman().global_position = scene.door_of("HouseB") + Vector3(0, 0, 8)
	scene._on_step_started(director.call(&"current_step"))
	assert_eq(scene.phase, RoundScene.Phase.WALK)
	assert_true(scene.postman().on_bike, "il roule jusqu'à la porte")
	scene.postman().global_position = scene.door_of(scene.target) + Vector3(0, 0, 0.6)
	await wait_physics_frames(3)
	assert_eq(scene.phase, RoundScene.Phase.EXERCISE)
	assert_false(scene.postman().on_bike, "il descend pour livrer")


func test_on_the_bike_he_goes_twice_as_fast() -> void:
	var on_foot: float = await _ridden_distance(false)
	var on_bike: float = await _ridden_distance(true)
	assert_almost_eq(on_bike / on_foot, 2.0, 0.15)


func test_the_bell_rings_on_the_bike_only() -> void:
	var sound: Node = get_node("/root/Sound")
	var postman: Postman = POSTMAN.instantiate() as Postman
	add_child_autofree(postman)
	postman._unhandled_input(_press(&"bell"))
	assert_eq(sound.played.count(&"bell"), 0, "à pied, pas de sonnette")
	postman.on_bike = true
	postman._unhandled_input(_press(&"bell"))
	assert_eq(sound.played.count(&"bell"), 1, "à vélo, elle sonne")


func test_the_bike_is_painted_like_the_village_and_follows_his_direction() -> void:
	var postman: Postman = POSTMAN.instantiate() as Postman
	postman.on_bike = true
	postman.controlled = false
	postman.walk_direction = Vector3(1, 0, 0)
	add_child_autofree(postman)
	await wait_physics_frames(3)
	var bike: Bike = postman.bike()
	assert_true(bike.visible)
	assert_eq(bike.wheel_count(), 2)
	var meshes: Array[Node] = bike.find_children("*", "MeshInstance3D", true, false)
	assert_gt(meshes.size(), 5)
	for mesh: Node in meshes:
		var material: ShaderMaterial = (mesh as MeshInstance3D).get_surface_override_material(0) as ShaderMaterial
		assert_not_null(material, "%s est peint, pas un aplat" % mesh.name)
		assert_eq(material.shader, PaintedFace.SHADER)
	assert_almost_eq(bike.global_basis.z.dot(Vector3.RIGHT), 1.0, 0.01, "le vélo roule vers là où il va")


func test_every_clip_of_the_gift_has_a_voice_for_every_pad() -> void:
	var fixture: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/round_texts.json"))
	var clips: Array = Array(RoundTexts.round_texts(fixture["week"])).map(func(c: String) -> String: return Speech.normalize(c))
	var raw: String = str(JSON.parse_string(FileAccess.get_file_as_string(RoundScene.LINES_PATH))["lines"]["bike_gift"])
	for profile: StringName in InputHints.GLYPHS:
		var gift: String = PostmanName.fill(raw.replace("{bell}", InputHints.glyph_for(profile, &"bell")))
		for clip: String in Speech.split_clips(gift):
			assert_true(clips.has(Speech.normalize(clip)), "pas de voix pour « %s »" % clip)
