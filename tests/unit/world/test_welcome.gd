extends GutTest
## #339 : un vrai début. Le premier jour, l'habitant accueille le facteur devant le bureau de poste, dit son
## métier, puis fait essayer marcher, agir et se faire lire, un contrôle à la fois, avant le premier exercice ;
## chaque écran dit aussi pourquoi. À partir de la deuxième tournée : une phrase, plus de leçon.

const SCENE: PackedScene = preload("res://scenes/main/round.tscn")
const DIRECTOR := preload("res://scripts/core/session_director.gd")
const WORD_BANK := preload("res://scripts/core/word_bank.gd")
const PROGRESS := preload("res://scripts/core/progress.gd")
const GAME_STATE := preload("res://scripts/core/game_state.gd")
const WEEK_PATH: String = "res://tests/fixtures/week_ce2.json"

var round_scene: RoundScene
var state: Node
var director: Node
var save_dir: String = ""
var stages: Array[StringName] = []
var spoken: Array[String] = []
var lines: Dictionary = {}
var voice_reading: bool = false


func before_each() -> void:
	save_dir = ProjectSettings.globalize_path("res://.godot/test_saves/welcome_%d" % Time.get_ticks_usec())
	lines = JSON.parse_string(FileAccess.get_file_as_string("res://data/round.json"))["lines"]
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
	stages.clear()
	spoken.clear()


func after_each() -> void:
	if DirAccess.dir_exists_absolute(save_dir):
		for f: String in DirAccess.get_files_at(save_dir):
			DirAccess.remove_absolute(save_dir.path_join(f))
	DirAccess.remove_absolute(save_dir)


func _round() -> RoundScene:
	round_scene = SCENE.instantiate() as RoundScene
	round_scene.autostart = false
	round_scene.fade_seconds = 0.0
	round_scene.director = director
	round_scene.speaker = func(text: String) -> void: spoken.append(text)
	round_scene.wait_for_speech = false
	round_scene.opening_pace = func(stage: StringName) -> void: stages.append(stage)
	add_child_autofree(round_scene)
	await wait_physics_frames(2)
	return round_scene


func _press(action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	round_scene._unhandled_input(event)


func _walk_a_little() -> void:
	await wait_physics_frames(2)
	round_scene.postman().global_position += Vector3(ControlsLesson.WALK_DISTANCE + 0.5, 0.0, 0.0)
	await wait_physics_frames(3)


func test_the_first_round_opens_with_an_inhabitant_who_greets_and_tells_the_job() -> void:
	await _round()
	round_scene.begin(5)
	await wait_physics_frames(2)
	assert_eq(round_scene.phase, RoundScene.Phase.WELCOME)
	assert_eq(stages.slice(0, 2), [&"greeting", &"job"])
	assert_eq(spoken.slice(0, 2), [lines["welcome_greeting"], lines["welcome_job"]], "dit à voix haute, en texte et en voix")
	assert_eq(round_scene.inhabitant().name_text(), "Madame Farine")
	assert_not_null(round_scene.get_node("Village/WorldView/World/PostOfficeSquare/Villager_mme_farine"), "elle se tient devant le bureau de poste")
	assert_true(str(lines["welcome_job"]).contains("lire"), "livrer = lire")


func test_each_control_is_shown_named_and_tried_once_before_going_on() -> void:
	await _round()
	round_scene.begin(5)
	await wait_physics_frames(2)
	assert_eq(stages.back(), &"move")
	assert_true(spoken.back().contains("ZQSD"), "le bouton est nommé : %s" % spoken.back())
	_press(&"interact")
	_press(&"read_aloud")
	await wait_physics_frames(2)
	assert_eq(stages.back(), &"move", "agir ou se faire lire ne passe pas l'étape de marche")
	await _walk_a_little()
	assert_eq(stages.back(), &"interact")
	assert_true(spoken.back().contains("Espace"))
	_press(&"read_aloud")
	await wait_physics_frames(2)
	assert_eq(stages.back(), &"interact", "se faire lire ne passe pas l'étape d'action")
	_press(&"interact")
	await wait_physics_frames(2)
	assert_eq(stages.back(), &"read_aloud")
	assert_true(spoken.back().contains("R"))
	assert_eq(round_scene.phase, RoundScene.Phase.WELCOME, "pas encore d'exercice")
	_press(&"read_aloud")
	await wait_physics_frames(3)
	assert_true(state.welcome_done)
	assert_eq(round_scene.phase, RoundScene.Phase.WALK, "les trois essayés : la tournée commence")


func _hold_voice_on_controls() -> void:
	voice_reading = true
	round_scene.opening_pace = func(stage: StringName) -> void:
		stages.append(stage)
		while voice_reading and stage in ControlsLesson.STEPS:
			await get_tree().process_frame


func test_a_control_pressed_while_its_line_is_still_read_counts_and_bravo_follows_the_voice() -> void:
	await _round()
	_hold_voice_on_controls()
	round_scene.begin(5)
	await wait_physics_frames(2)
	assert_eq(stages.back(), &"move")
	round_scene.postman().global_position += Vector3(ControlsLesson.WALK_DISTANCE + 0.5, 0.0, 0.0)
	await wait_physics_frames(3)
	assert_eq(round_scene.controls().current(), &"interact", "marcher pendant la lecture compte")
	assert_eq(stages.back(), &"move", "le bravo attend la fin de la voix")
	voice_reading = false
	await wait_physics_frames(3)
	assert_eq(stages.slice(-2), [&"move_ok", &"interact"], str(stages))
	voice_reading = true
	_press(&"interact")
	await wait_physics_frames(1)
	_press(&"read_aloud")
	voice_reading = false
	await wait_physics_frames(6)
	assert_true(state.welcome_done, "un seul appui sur R pendant sa phrase suffit")


func test_the_first_round_screens_say_why()-> void:
	await _round()
	round_scene.begin(5)
	await wait_physics_frames(2)
	await _walk_a_little()
	await wait_physics_frames(2)
	_press(&"interact")
	await wait_physics_frames(2)
	_press(&"read_aloud")
	await wait_physics_frames(4)
	assert_eq(round_scene.phase, RoundScene.Phase.WALK, "les trois essayés : la marche vers la première livraison commence")
	var reason: String = lines["first_walk"]["delivery"][round_scene.target]
	assert_true(reason.contains("attend son colis"), "la marche dit pour qui est le colis : %s" % reason)
	assert_true(round_scene.instruction_text().ends_with(reason), round_scene.instruction_text())
	assert_has(spoken, round_scene.instruction_text(), "et le dit à voix haute")


func test_from_the_second_round_the_opening_is_one_line_and_no_lesson() -> void:
	var plan := SessionPlan.new()
	plan.date = "2026-12-01"
	state.finish_round(plan, "2026-W52", [], 600.0, 0.0)
	state.mark_welcome_done()
	await _round()
	round_scene.begin(5)
	await wait_physics_frames(3)
	assert_eq(stages, [&"short"], str(stages))
	assert_eq(spoken[0], lines["short_greeting"])
	assert_null(round_scene.controls(), "pas de leçon des contrôles la deuxième fois")
	assert_eq(round_scene.phase, RoundScene.Phase.WALK, "la marche vers la première livraison commence aussitôt")
	for reason: String in lines["first_walk"]["delivery"].values():
		assert_false(round_scene.instruction_text().contains(reason), round_scene.instruction_text())
