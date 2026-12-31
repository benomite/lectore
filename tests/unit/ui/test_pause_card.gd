extends GutTest
## #303 : Start / + (ou Échap tenu) ouvre la carte de pause à tout moment d'une tournée : le monde
## s'arrête, la carte propose Continuer, Volume du son et Retour à l'écran titre (lus à voix haute) ;
## le retour au titre garde la tournée à son étape et « Le village » la reprend.

const MAIN: PackedScene = preload("res://scenes/main/main.tscn")
const DIRECTOR := preload("res://scripts/core/session_director.gd")
const WORD_BANK := preload("res://scripts/core/word_bank.gd")
const PROGRESS := preload("res://scripts/core/progress.gd")
const GAME_STATE := preload("res://scripts/core/game_state.gd")
const SOUND := preload("res://scripts/core/sound.gd")
const WEEK_PATH: String = "res://tests/fixtures/week_ce2.json"
const SEED: int = 7

var main: Main
var director: Node
var state: Node
var sound: Node
var spoken: Array[String] = []
var save_dir: String = ""


func before_each() -> void:
	spoken.clear()
	save_dir = ProjectSettings.globalize_path("res://.godot/test_saves/pause_%d" % Time.get_ticks_usec())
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
	sound = SOUND.new()
	sound.autoload_assets = false
	sound.game_state = state
	add_child_autofree(sound)
	main = MAIN.instantiate() as Main
	main.autostart_round = false
	main.get_node("Title").takes_its_time = false
	add_child_autofree(main)
	await wait_process_frames(6)


func after_each() -> void:
	get_tree().paused = false
	if not DirAccess.dir_exists_absolute(save_dir):
		return
	for f: String in DirAccess.get_files_at(save_dir):
		DirAccess.remove_absolute(save_dir.path_join(f))
	DirAccess.remove_absolute(save_dir)


func _start_round() -> void:
	main.start_round()
	main.round_scene.director = director
	main.round_scene.speaker = _remember
	main.round_scene.wait_for_speech = false
	main.round_scene.start(SEED)
	await wait_process_frames(2)


func _remember(text: String) -> void:
	spoken.append(text)


static func _action(name: StringName) -> InputEventAction:
	var event := InputEventAction.new()
	event.action = name
	event.pressed = true
	return event


func _open_pause() -> PauseCard:
	main._input(_action(&"pause"))
	var card: PauseCard = main.pause_card
	card.speaker = _remember
	card.sound = sound
	return card


func test_start_opens_the_card_and_the_world_stops() -> void:
	await _start_round()
	var card: PauseCard = _open_pause()
	assert_not_null(card, "Start / + ouvre la carte")
	assert_true(get_tree().paused, "le monde s'arrête")
	assert_eq(card.continue_button().text, "Continuer")
	assert_eq(card.title_button().text, "Retour à l'écran titre")
	assert_string_contains(card.volume_button().text, "Volume du son")
	assert_true(card.continue_button().has_focus())


func test_the_card_does_not_open_on_the_title_screen() -> void:
	main._input(_action(&"pause"))
	assert_null(main.pause_card)
	assert_false(get_tree().paused)


func test_holding_escape_opens_the_card_but_tapping_it_does_not() -> void:
	await _start_round()
	main.escape_held = func() -> bool: return true
	main._process(LongPress.HOLD_SECONDS / 2.0)
	assert_null(main.pause_card, "un appui court ne fait rien")
	main._process(LongPress.HOLD_SECONDS)
	assert_not_null(main.pause_card, "Échap tenu ouvre la carte")
	assert_true(get_tree().paused)


func test_the_world_really_stops_while_the_card_is_open() -> void:
	await _start_round()
	var postman: Postman = main.round_scene.postman()
	assert_true(postman.can_process(), "hors pause, le monde tourne")
	_open_pause()
	assert_false(postman.can_process(), "le facteur est arrêté")
	assert_false(main.round_scene.can_process(), "la tournée est arrêtée")
	assert_true(main.pause_card.can_process(), "la carte, elle, répond")


func test_each_word_is_read_aloud() -> void:
	await _start_round()
	var card: PauseCard = _open_pause()
	card.volume_button().grab_focus()
	card.title_button().grab_focus()
	assert_has(spoken, "Volume du son", "le volume se lit sans son chiffre")
	assert_has(spoken, "Retour à l'écran titre")
	assert_eq(card.volume_button().read_text(), "Volume du son")


func test_continue_closes_the_card_and_the_world_runs_again() -> void:
	await _start_round()
	var card: PauseCard = _open_pause()
	card.continue_requested.emit()
	assert_null(main.pause_card)
	assert_false(get_tree().paused)
	assert_not_null(main.round_scene, "la tournée est toujours là")
	assert_false(main.title().visible)


func test_start_again_while_open_continues() -> void:
	await _start_round()
	_open_pause()
	main.pause_card._unhandled_input(_action(&"pause"))
	assert_null(main.pause_card)
	assert_false(get_tree().paused)


func test_the_volume_row_changes_the_volume_and_keeps_it() -> void:
	await _start_round()
	var card: PauseCard = _open_pause()
	var level: int = card.volume_level()
	card.change_volume(-1)
	assert_eq(card.volume_level(), level - 1)
	assert_lt(sound.sfx_volume, AudioMix.sfx_for_level(level))
	assert_eq(state.sfx_volume, sound.sfx_volume, "gardé pour la prochaine fois")
	assert_string_contains(card.volume_button().text, str(level - 1))
	card.change_volume(-AudioMix.LEVELS)
	assert_eq(card.volume_level(), 0)
	card.change_volume(-1)
	assert_eq(card.volume_level(), 0, "jamais en dessous de zéro")
	card.change_volume(AudioMix.LEVELS * 2)
	assert_eq(card.volume_level(), AudioMix.LEVELS)


func test_back_to_the_title_screen_keeps_the_round_at_its_step() -> void:
	await _start_round()
	var step_before: int = director.current
	var plan_seed: int = director.plan.seed
	var sort_step: Dictionary = director.current_step()
	director.complete_step(_right_answers(sort_step))
	var step_reached: int = director.current
	assert_eq(step_reached, step_before + 1)
	var card: PauseCard = _open_pause()
	card.title_requested.emit()
	assert_null(main.round_scene, "la tournée est quittée")
	assert_null(main.pause_card)
	assert_false(get_tree().paused)
	assert_true(main.title().visible, "retour à l'écran titre")
	var steps_before: Array[String] = _templates(director.steps)
	director = _new_director()
	await _start_round_again()
	assert_eq(director.plan.seed, plan_seed, "la même tournée")
	assert_eq(_templates(director.steps), steps_before, "les mêmes étapes")
	assert_eq(director.current, step_reached, "reprise à la même étape")
	assert_eq(director.results.size(), _right_answers(sort_step).size(), "ses résultats sont gardés")
	assert_eq(main.round_scene.target, str(director.current_step()["place"]), "le facteur est envoyé à la bonne porte")


func _templates(steps: Array[Dictionary]) -> Array[String]:
	var out: Array[String] = []
	for step: Dictionary in steps:
		var request: ExerciseRequest = step.get("request")
		out.append("%s %s %s" % [step.get("template", ""), step["place"], request.item_ids() if request != null else []])
	return out


func _new_director() -> Node:
	var fresh: Node = autofree(DIRECTOR.new())
	fresh.word_bank = director.word_bank
	fresh.progress = director.progress
	fresh.game_state = state
	return fresh


func _start_round_again() -> void:
	main.start_round()
	main.round_scene.director = director
	main.round_scene.speaker = _remember
	main.round_scene.wait_for_speech = false
	main.round_scene.start()
	await wait_process_frames(2)


static func _right_answers(step: Dictionary) -> Array[ExerciseResult]:
	var out: Array[ExerciseResult] = []
	for id: String in (step["request"] as ExerciseRequest).item_ids():
		var result := ExerciseResult.new()
		result.item_id = id
		result.attempts = 1
		result.success = true
		out.append(result)
	return out
