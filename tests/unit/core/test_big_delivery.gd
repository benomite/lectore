extends GutTest
## #71 : au 3e tour de la semaine, SessionDirector joue la livraison de la règle (#245) puis la grande
## livraison (la lettre dictée, mot après mot sur le gabarit typewriter) au lieu du tri et des 3 livraisons ; les tours 1, 2 et 4
## restent normaux. Les résultats vont à Progress, la tournée à l'historique, et le résumé dit si
## la grande livraison est réussie (tous les mots écrits, réponse jamais montrée).

const DIRECTOR := preload("res://scripts/core/session_director.gd")
const WORD_BANK := preload("res://scripts/core/word_bank.gd")
const PROGRESS := preload("res://scripts/core/progress.gd")
const GAME_STATE := preload("res://scripts/core/game_state.gd")
const WEEK_PATH: String = "res://tests/fixtures/week_ce2.json"
const NORMAL: Array[String] = ["sort", "delivery", "delivery", "delivery", "return"]
## La règle de la semaine (`pluriel_s_x` dans tests/fixtures/week_ce2.json) se joue avant la lettre.
const BIG: Array[String] = ["delivery", "big", "return"]

var director: Node
var progress: Node
var state: Node
var save_dir: String = ""


func before_each() -> void:
	save_dir = ProjectSettings.globalize_path("res://.godot/test_saves/big_%d" % Time.get_ticks_usec())
	var bank: Node = autofree(WORD_BANK.new())
	assert_true(bank.load_file(WEEK_PATH))
	progress = autofree(PROGRESS.new())
	state = autofree(GAME_STATE.new())
	state.save_dir = save_dir
	state.progress = progress
	director = autofree(DIRECTOR.new())
	director.word_bank = bank
	director.progress = progress
	director.game_state = state


func after_each() -> void:
	if DirAccess.dir_exists_absolute(save_dir):
		for f: String in DirAccess.get_files_at(save_dir):
			DirAccess.remove_absolute(save_dir.path_join(f))
	DirAccess.remove_absolute(save_dir)


func _results(step: Dictionary, success: bool) -> Array[ExerciseResult]:
	var out: Array[ExerciseResult] = []
	for id: String in (step["request"] as ExerciseRequest).item_ids():
		var r := ExerciseResult.new()
		r.item_id = id
		r.success = success
		r.attempts = 1 if success else RetryFlow.DEFAULT_MAX_ATTEMPTS
		if not success:
			r.help_used.append(RetryFlow.ANSWER_SHOWN)
		out.append(r)
	return out


## Joue une tournée en entier ; rend les genres d'étapes et le résumé.
func _round(seed: int, success: bool = true) -> Dictionary:
	director.start_round(seed, "2026-12-21")
	var kinds: Array[String] = []
	while director.current_step()["kind"] != "return":
		kinds.append(director.current_step()["kind"])
		director.complete_step(_results(director.current_step(), success))
	kinds.append("return")
	return {"kinds": kinds, "summary": director.finish_round()}


func test_round_three_is_the_big_delivery_and_the_others_are_normal() -> void:
	assert_eq(_round(1)["kinds"], NORMAL, "tour 1")
	assert_eq(_round(2)["kinds"], NORMAL, "tour 2")
	assert_eq(_round(3)["kinds"], BIG, "tour 3 : la grande livraison")
	assert_eq(_round(4)["kinds"], NORMAL, "tour 4")
	assert_eq(_round(5)["kinds"], NORMAL, "tour 5")


func test_the_big_step_dictates_a_short_letter_of_week_words_on_the_typewriter() -> void:
	_round(1)
	_round(2)
	director.start_round(3, "2026-12-21")
	assert_eq(director.current_step()["template"], "parcel_count", "d'abord la règle")
	director.complete_step(_results(director.current_step(), true))
	var step: Dictionary = director.current_step()
	var request: ExerciseRequest = step["request"]
	assert_eq(step["template"], "typewriter")
	assert_eq(request.item_ids().size(), LetterBuilder.MAX_SENTENCES, "une lettre courte : quelques mots de la semaine")
	assert_not_null(director.instantiate("typewriter"), "le gabarit existe")
	var sentences: Array = request.context["letter"]
	assert_between(sentences.size(), 4, 6, "4 à 6 phrases")
	assert_eq(sentences.map(func(s: Dictionary) -> String: return s["word_id"]), Array(request.item_ids()), "chaque phrase porte un mot de la semaine")


func test_big_delivery_results_go_to_progress_and_the_round_to_the_history() -> void:
	_round(1)
	_round(2)
	var before: int = state.history().size()
	var played: Dictionary = _round(3)
	assert_eq(state.history().size(), before + 1, "la tournée est dans l'historique")
	assert_eq(state.history()[-1]["role"], "succeed")
	var letter_words: Array = (director.steps[1]["request"] as ExerciseRequest).item_ids()
	for id: String in letter_words:
		assert_true(progress.words.has(id), "« %s » est dans Progress" % id)
	var rule_items: int = (director.steps[0]["request"] as ExerciseRequest).items.size()
	assert_eq((state.history()[-1]["results"] as Array).size(), rule_items + LetterBuilder.MAX_SENTENCES, "un résultat par item de la règle et par mot de la lettre")
	assert_true(played["summary"]["big_delivery_success"])


func test_summary_says_whether_the_big_delivery_succeeded() -> void:
	_round(1)
	_round(2)
	var good: Dictionary = _round(3, true)["summary"]
	assert_true(good["big_delivery_success"], "tous les mots écrits seul")
	assert_false(good["notable"].is_empty(), "l'objet notable (#72)")


func test_a_shown_answer_means_no_success_but_still_a_stamp_and_a_reward() -> void:
	_round(1)
	_round(2)
	var summary: Dictionary = _round(3, false)["summary"]
	assert_false(summary["big_delivery_success"])
	assert_true(summary["notable"].is_empty())
	assert_eq(summary["stamps"], 3, "le tampon est donné quand même")
	assert_false(summary["reward"].is_empty())


func test_a_missing_template_never_blocks_the_big_round() -> void:
	_round(1)
	_round(2)
	director.start_round(3, "2026-12-21")
	director.complete_step([])
	assert_eq(director.current_step()["kind"], "big", "sans résultat on passe à la lettre")
	director.complete_step([])
	assert_eq(director.current_step()["kind"], "return", "sans résultat on passe au retour")
	assert_false(director.finish_round()["big_delivery_success"])
