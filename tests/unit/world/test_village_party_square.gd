extends GutTest
## #327 : après la dernière tournée de la semaine, le retour au bureau de poste mène à la place décorée pour la
## fête : guirlandes entre les lampadaires, lanternes, habitants rassemblés ; chacun dit une phrase de la semaine ;
## l'objet notable est donné ; la fête dure jusqu'à ce que l'enfant la finisse, puis c'est le temps libre.

const SCENE: PackedScene = preload("res://scenes/main/round.tscn")
const DIRECTOR := preload("res://scripts/core/session_director.gd")
const WORD_BANK := preload("res://scripts/core/word_bank.gd")
const PROGRESS := preload("res://scripts/core/progress.gd")
const GAME_STATE := preload("res://scripts/core/game_state.gd")
const WEEK_PATH: String = "res://tests/fixtures/week_ce2.json"

var round_scene: RoundScene
var director: Node
var state: Node
var save_dir: String = ""
var spoken: Array[String] = []


func before_each() -> void:
	save_dir = ProjectSettings.globalize_path("res://.godot/test_saves/party_square_%d" % Time.get_ticks_usec())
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
	round_scene = SCENE.instantiate() as RoundScene
	round_scene.autostart = false
	round_scene.fade_seconds = 0.0
	round_scene.director = director
	round_scene.speaker = func(text: String) -> void: spoken.append(text)
	round_scene.wait_for_speech = false
	add_child_autofree(round_scene)
	await wait_physics_frames(2)


func after_each() -> void:
	if DirAccess.dir_exists_absolute(save_dir):
		for f: String in DirAccess.get_files_at(save_dir):
			DirAccess.remove_absolute(save_dir.path_join(f))
		DirAccess.remove_absolute(save_dir)


func _play_round_without_scene(seed: int) -> void:
	director.start_round(seed, "2026-12-21")
	while director.current_step()["kind"] != "return":
		director.complete_step([])
	director.finish_round()


func _finish_the_round_at_the_post_office(big_success: bool) -> void:
	director.step_started.connect(func(step: Dictionary) -> void:
		if step.get("kind", "") == "return":
			director.big_delivery_success = big_success)
	round_scene.start(7)
	while director.is_running():
		director.complete_step([])
	assert_eq(round_scene.phase, RoundScene.Phase.RETURN, "le facteur, déjà au bureau, y est arrivé")
	var screen: RoundReturn = round_scene.return_screen()
	screen.min_show_s = 0.0
	while screen.visible:
		screen.close()


func _interact() -> InputEventAction:
	var event := InputEventAction.new()
	event.action = &"interact"
	event.pressed = true
	return event


func _start_the_party() -> void:
	_play_round_without_scene(1)
	_play_round_without_scene(2)
	await _finish_the_round_at_the_post_office(true)


func test_the_return_of_the_third_round_leads_to_the_party_not_to_free_time() -> void:
	await _start_the_party()
	assert_eq(round_scene.phase, RoundScene.Phase.PARTY)
	assert_false(round_scene.postman().controlled == false, "le facteur marche à la fête")


func test_the_square_is_decorated_with_lanterns_and_bunting_between_the_lamp_posts() -> void:
	await _start_the_party()
	var decor: PartyDecor = round_scene.party_decor()
	assert_not_null(decor)
	var posts: Array[Vector3] = PartyDecor.lamp_posts()
	assert_eq(decor.lanterns.size(), posts.size(), "une lanterne à chaque lampadaire")
	var painted_bunting: int = posts.size() - 1 if ResourceLoader.exists(PartyDecor.GARLAND_PATH) else 0
	assert_eq(decor.garlands.size(), painted_bunting, "une guirlande entre deux lampadaires voisins")
	for garland: Node3D in decor.garlands:
		assert_gt(garland.global_position.y, 2.0, "accrochée haut, au-dessus du facteur")


func test_the_inhabitants_are_gathered_on_the_square_as_standing_characters() -> void:
	await _start_the_party()
	var expected: Array = ContextPicker.load_characters().keys()
	expected.sort()
	var guests: Array[String] = round_scene.party_guest_ids()
	guests.sort()
	assert_eq(guests, expected as Array[String], "tous les habitants sont là")
	for id: String in guests:
		var guest: Node3D = round_scene.party_guest(id)
		assert_not_null(guest.get_node_or_null("Painting"), "debout sur sa planche peinte, pas un portrait flottant")
		assert_almost_eq(guest.global_position.y, 0.0, 0.01)


func test_each_inhabitant_says_his_line_on_the_white_label_when_the_postman_comes_near() -> void:
	await _start_the_party()
	for id: String in round_scene.party_guest_ids():
		var guest: Node3D = round_scene.party_guest(id)
		round_scene.postman().global_position = guest.global_position + Vector3(0, 0, 0.8)
		await wait_physics_frames(2)
		assert_ne(round_scene.party_line(id), "")
		assert_eq(round_scene.bubble_text(), round_scene.party_line(id), "sa phrase sur l'étiquette")
		assert_true(spoken.has(round_scene.party_line(id)), "lue à voix haute")


func test_the_notable_object_is_given_during_the_party_and_announced_aloud() -> void:
	await _start_the_party()
	var given: String = str(director.summary["notable"]["text"])
	assert_ne(given, "")
	assert_string_contains(round_scene.instruction_text(), given)
	assert_true(spoken.any(func(text: String) -> bool: return text.contains(given)))
	assert_eq(round_scene.return_screen().notable_line_text(), "", "pas annoncé deux fois")


func test_the_party_lasts_until_the_child_ends_it_and_then_free_time_begins() -> void:
	await _start_the_party()
	await wait_physics_frames(5)
	assert_eq(round_scene.phase, RoundScene.Phase.PARTY, "elle ne finit pas toute seule")
	round_scene._unhandled_input(_interact())
	assert_eq(round_scene.phase, RoundScene.Phase.PARTY, "l'appui qui a fermé le retour ne la ferme pas")
	var guest_id: String = round_scene.party_guest_ids()[0]
	round_scene.postman().global_position = round_scene.party_guest(guest_id).global_position + Vector3(0, 0, 0.8)
	await wait_physics_frames(2)
	assert_ne(round_scene.bubble_text(), "", "la phrase de l'invité est affichée")
	round_scene._party_age = RoundScene.PARTY_MIN_SECONDS
	round_scene._unhandled_input(_interact())
	assert_eq(round_scene.phase, RoundScene.Phase.FREE)
	assert_eq(round_scene.bubble_text(), "", "la phrase d'un invité parti ne reste pas sur l'étiquette")
	assert_null(round_scene.party_decor(), "la place redevient la place normale")
	assert_eq(round_scene.party_guest_ids().size(), 0)
	assert_true(round_scene.postman().controlled)
	assert_ne(round_scene.instruction_text(), "", "le temps libre a sa phrase")


func test_the_next_week_starts_with_the_normal_square() -> void:
	await _start_the_party()
	round_scene._party_age = RoundScene.PARTY_MIN_SECONDS
	round_scene.end_party()
	state.start_new_week()
	round_scene.start(8)
	assert_null(round_scene.party_decor())
	assert_eq(round_scene.party_guest_ids().size(), 0)
	assert_ne(round_scene.phase, RoundScene.Phase.PARTY)


func test_a_round_before_the_third_has_no_party() -> void:
	await _finish_the_round_at_the_post_office(false)
	assert_eq(round_scene.phase, RoundScene.Phase.FREE)
	assert_null(round_scene.party_decor())
