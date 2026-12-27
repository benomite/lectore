extends GutTest
## #303 : une tournée laissée en pause reprend à la même étape ; une tournée finie, ou une autre
## semaine, ne reprend rien.

const DIRECTOR := preload("res://scripts/core/session_director.gd")
const WORD_BANK := preload("res://scripts/core/word_bank.gd")
const PROGRESS := preload("res://scripts/core/progress.gd")
const GAME_STATE := preload("res://scripts/core/game_state.gd")
const WEEK_PATH: String = "res://tests/fixtures/week_ce2.json"
const SEED: int = 11

var bank: Node
var progress: Node
var state: Node
var save_dir: String = ""


func before_each() -> void:
	save_dir = ProjectSettings.globalize_path("res://.godot/test_saves/resume_%d" % Time.get_ticks_usec())
	bank = autofree(WORD_BANK.new())
	assert_true(bank.load_file(WEEK_PATH))
	progress = autofree(PROGRESS.new())
	state = autofree(GAME_STATE.new())
	state.save_dir = save_dir
	state.progress = progress


func after_each() -> void:
	if not DirAccess.dir_exists_absolute(save_dir):
		return
	for f: String in DirAccess.get_files_at(save_dir):
		DirAccess.remove_absolute(save_dir.path_join(f))
	DirAccess.remove_absolute(save_dir)


func _director() -> Node:
	var director: Node = autofree(DIRECTOR.new())
	director.word_bank = bank
	director.progress = progress
	director.game_state = state
	return director


static func _answers(step: Dictionary, success: bool) -> Array[ExerciseResult]:
	var out: Array[ExerciseResult] = []
	for id: String in (step["request"] as ExerciseRequest).item_ids():
		var result := ExerciseResult.new()
		result.item_id = id
		result.attempts = 1 if success else 3
		result.success = success
		out.append(result)
	return out


func _play_until(director: Node, step_index: int) -> void:
	while director.current < step_index:
		director.complete_step(_answers(director.current_step(), true))


func _step_signature(director: Node) -> Array[String]:
	var out: Array[String] = []
	for step: Dictionary in director.steps:
		var request: ExerciseRequest = step.get("request")
		out.append("%s %s %s" % [step.get("template", ""), step["place"], request.item_ids() if request != null else []])
	return out


func test_the_next_round_resumes_at_the_step_where_the_child_left() -> void:
	var first: Node = _director()
	first.start_round(SEED)
	_play_until(first, 2)
	var signature: Array[String] = _step_signature(first)
	assert_true(first.save_for_later())
	var second: Node = _director()
	second.start_round()
	assert_eq(second.plan.seed, SEED)
	assert_eq(_step_signature(second), signature, "les mêmes étapes, même si la progression a bougé")
	assert_eq(second.current, 2, "reprise à la même étape")
	assert_eq(second.results.size(), first.results.size(), "les résultats déjà joués sont gardés")


func test_the_resume_survives_closing_the_game() -> void:
	var first: Node = _director()
	first.start_round(SEED)
	_play_until(first, 2)
	first.save_for_later()
	var reopened: Node = autofree(GAME_STATE.new())
	reopened.save_dir = save_dir
	reopened.progress = autofree(PROGRESS.new())
	reopened.load_all()
	var second: Node = _director()
	second.game_state = reopened
	second.progress = reopened.progress
	second.start_round()
	assert_eq(second.current, 2)
	assert_eq(second.plan.seed, SEED)
	assert_eq(second.steps.size(), first.steps.size())


func test_a_finished_round_leaves_nothing_to_resume() -> void:
	var first: Node = _director()
	first.start_round(SEED)
	_play_until(first, first.steps.size() - 1)
	first.save_for_later()
	assert_false(state.round_resume().is_empty())
	first.finish_round()
	assert_true(state.round_resume().is_empty())
	var next: Node = _director()
	next.start_round()
	assert_eq(next.current, 0, "une nouvelle tournée commence au début")


func test_saving_outside_a_round_does_nothing() -> void:
	var director: Node = _director()
	assert_false(director.save_for_later())
	assert_true(state.round_resume().is_empty())


func test_a_new_week_from_the_parent_drops_the_paused_round() -> void:
	var first: Node = _director()
	first.start_round(SEED)
	_play_until(first, 2)
	first.save_for_later()
	state.start_new_week()
	var second: Node = _director()
	second.start_round()
	assert_eq(second.current, 0)


func test_a_round_of_another_week_is_not_resumed() -> void:
	var first: Node = _director()
	first.start_round(SEED)
	_play_until(first, 2)
	first.save_for_later()
	var saved: Dictionary = state.round_resume().duplicate()
	saved["week"] = "une-autre-semaine"
	state.save_round_resume(saved)
	var second: Node = _director()
	second.start_round()
	assert_eq(second.current, 0)


func test_an_explicit_seed_always_starts_a_new_round() -> void:
	var first: Node = _director()
	first.start_round(SEED)
	_play_until(first, 2)
	first.save_for_later()
	var second: Node = _director()
	second.start_round(SEED + 1)
	assert_eq(second.current, 0)
	assert_eq(second.plan.seed, SEED + 1)


func test_the_pause_volume_levels_stay_inside_their_range() -> void:
	assert_eq(AudioMix.level_of(AudioMix.sfx_for_level(3)), 3)
	assert_eq(AudioMix.level_of(2.0), AudioMix.LEVELS)
	assert_eq(AudioMix.level_of(-1.0), 0)
	assert_eq(AudioMix.sfx_for_level(AudioMix.LEVELS + 4), 1.0)
	assert_almost_eq(AudioMix.music_for_level(AudioMix.LEVELS), AudioMix.DEFAULT_MUSIC / AudioMix.DEFAULT_SFX, 0.001)
