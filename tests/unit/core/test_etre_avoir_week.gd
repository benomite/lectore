extends GutTest
## #245 : le parent choisit « être et avoir au présent » pour la semaine ; les trois tournées jouées
## par SessionDirector mêlent la règle et les 10 mots, sans se répéter, en 10 à 15 minutes, et la
## semaine fait rencontrer chaque personne des deux verbes.

const DIRECTOR := preload("res://scripts/core/session_director.gd")
const WORD_BANK := preload("res://scripts/core/word_bank.gd")
const PROGRESS := preload("res://scripts/core/progress.gd")
const GAME_STATE := preload("res://scripts/core/game_state.gd")
const WEEK_PATH: String = "res://tests/fixtures/week_ce2.json"
const RULE_ID: String = "etre_avoir_present"
const ROUNDS: int = 3
const WEEKS: int = 15
const DAY: String = "2026-12-28"

var director: Node
var bank: Node
var state: Node
var save_dir: String = ""
var rule: Dictionary


func before_each() -> void:
	save_dir = ProjectSettings.globalize_path("res://.godot/test_saves/etre_avoir_%d" % Time.get_ticks_usec())
	rule = RuleCatalog.load_rule(RULE_ID)
	bank = autofree(WORD_BANK.new())
	assert_true(bank.load_file(WEEK_PATH))
	bank.rule_id = RULE_ID
	var progress: Node = autofree(PROGRESS.new())
	state = autofree(GAME_STATE.new())
	state.save_dir = save_dir
	state.progress = progress
	director = autofree(DIRECTOR.new())
	director.word_bank = bank
	director.progress = progress
	director.game_state = state


func after_each() -> void:
	_clear_save()
	DirAccess.remove_absolute(save_dir)


func _clear_save() -> void:
	if not DirAccess.dir_exists_absolute(save_dir):
		return
	for f: String in DirAccess.get_files_at(save_dir):
		DirAccess.remove_absolute(save_dir.path_join(f))


## Une semaine neuve de trois tournées, jouées en entier : `[{ steps, minutes, item_ids }]`.
func _play_week(week_seed: int) -> Array[Dictionary]:
	_clear_save()
	state.week_offset = 0
	director.progress.words = {}
	var out: Array[Dictionary] = []
	for round_index: int in ROUNDS:
		director.start_round(week_seed * 100 + round_index, WordProgress.add_days(DAY, round_index * 2))
		var round_steps: Array[Dictionary] = director.steps.duplicate()
		var estimated_seconds: int = director.estimated_seconds()
		var ids: Array[String] = []
		while director.current_step()["kind"] != RoundBuilder.KIND_RETURN:
			var results: Array[ExerciseResult] = []
			for id: String in (director.current_step()["request"] as ExerciseRequest).item_ids():
				var result := ExerciseResult.new()
				result.item_id = id
				result.success = true
				result.attempts = 1
				results.append(result)
				ids.append(id)
			director.complete_step(results)
		director.finish_round()
		out.append({"steps": round_steps, "minutes": estimated_seconds / 60.0, "item_ids": ids})
	return out


func _templates(round_steps: Array[Dictionary]) -> Array[String]:
	var out: Array[String] = []
	for step: Dictionary in round_steps:
		if step["kind"] != RoundBuilder.KIND_RETURN:
			out.append(str(step["template"]))
	return out


func _rule_item_ids() -> Dictionary:
	var out: Dictionary = {}
	for item: Dictionary in ConjugationChoice.items_from_rule(rule) + MissingWord.items_from_rule(rule) + LivingSentence.items_from_rule(rule):
		out[item["id"]] = item
	return out


func test_each_round_mixes_conjugation_deliveries_and_the_ten_words() -> void:
	var rule_templates: PackedStringArray = RuleCatalog.templates_of(RULE_ID)
	for week_seed: int in WEEKS:
		var week: Array[Dictionary] = _play_week(week_seed)
		for round_index: int in ROUNDS:
			var played: Dictionary = week[round_index]
			var conjugation: Array = _templates(played["steps"]).filter(func(t: String) -> bool: return rule_templates.has(t))
			assert_gt(conjugation.size(), 0, "semaine %d, tournée %d : une livraison de conjugaison" % [week_seed, round_index + 1])
			if round_index == ROUNDS - 1:
				var written: Array = played["item_ids"].filter(func(id: String) -> bool: return bank.words.any(func(w: Dictionary) -> bool: return w["id"] == id))
				assert_eq(written.size(), LetterBuilder.MAX_SENTENCES, "semaine %d : la lettre de la grande livraison porte %d mots" % [week_seed, LetterBuilder.MAX_SENTENCES])
				continue
			var words_played: Array = played["item_ids"].filter(func(id: String) -> bool: return bank.words.any(func(w: Dictionary) -> bool: return w["id"] == id))
			assert_gt(words_played.size(), 0, "semaine %d, tournée %d : des mots de la semaine sont joués" % [week_seed, round_index + 1])


func test_all_three_exercises_appear_and_no_two_rounds_in_a_row_play_the_same_sequence() -> void:
	for week_seed: int in WEEKS:
		var week: Array[Dictionary] = _play_week(week_seed)
		var templates: Dictionary = {}
		for round_index: int in ROUNDS:
			for template: String in _templates(week[round_index]["steps"]):
				templates[template] = true
			if round_index > 0:
				assert_ne(_templates(week[round_index]["steps"]), _templates(week[round_index - 1]["steps"]),
					"semaine %d : tournées %d et %d" % [week_seed, round_index, round_index + 1])
		assert_true(templates.has(ConjugationChoice.TEMPLATE), "semaine %d : la lettre mouillée" % week_seed)
		assert_true(templates.has(MissingWord.TEMPLATE), "semaine %d : la phrase à trou" % week_seed)
		assert_true(templates.has(LivingSentence.TEMPLATE), "semaine %d : la phrase vivante" % week_seed)


func test_no_two_deliveries_of_a_round_play_the_same_exercise() -> void:
	for week_seed: int in WEEKS:
		var week: Array[Dictionary] = _play_week(week_seed)
		for round_index: int in ROUNDS:
			var templates: Array[String] = _templates(week[round_index]["steps"])
			for template: String in templates:
				assert_eq(templates.count(template), 1, "semaine %d, tournée %d : %s joué deux fois (%s)" % [week_seed, round_index + 1, template, templates])


func test_the_big_round_plays_both_rule_exercises_then_dictates_the_letter_in_another_house() -> void:
	for week_seed: int in WEEKS:
		var big_round: Array[Dictionary] = _play_week(week_seed)[ROUNDS - 1]["steps"]
		assert_eq(big_round.map(func(s: Dictionary) -> String: return s["kind"]), ["delivery", "delivery", "big", "return"])
		var places: Array = big_round.slice(0, 3).map(func(s: Dictionary) -> String: return s["place"])
		assert_eq(places.size(), _unique(places).size(), "semaine %d : une maison par étape (%s)" % [week_seed, places])


func test_at_least_half_of_the_deliveries_of_every_round_practise_the_rule() -> void:
	var rule_templates: PackedStringArray = RuleCatalog.templates_of(RULE_ID)
	for week_seed: int in WEEKS:
		var week: Array[Dictionary] = _play_week(week_seed)
		for round_index: int in ROUNDS:
			var deliveries: Array[String] = []
			for step: Dictionary in week[round_index]["steps"]:
				if step["kind"] == RoundBuilder.KIND_DELIVERY or step["kind"] == RoundBuilder.KIND_BIG:
					deliveries.append(str(step["template"]))
			var on_the_rule: int = deliveries.filter(func(t: String) -> bool: return rule_templates.has(t)).size()
			assert_gte(on_the_rule * 2, deliveries.size(), "semaine %d, tournée %d : %s" % [week_seed, round_index + 1, deliveries])


func test_the_week_opens_on_the_living_sentence() -> void:
	for week_seed: int in WEEKS:
		var first_step: Dictionary = _play_week(week_seed)[0]["steps"][0]
		assert_eq(first_step["template"], LivingSentence.TEMPLATE, "semaine %d" % week_seed)


func test_the_living_sentences_of_a_week_bring_every_form_of_both_verbs_to_life() -> void:
	var scenes: Dictionary = {}
	for item: Dictionary in LivingSentence.items_from_rule(rule):
		scenes[item["id"]] = item["form"]
	for week_seed: int in WEEKS:
		var met: Dictionary = {}
		for played: Dictionary in _play_week(week_seed):
			for id: String in played["item_ids"]:
				if scenes.has(id):
					met[scenes[id]] = true
		for item: Dictionary in ConjugationChoice.items_from_rule(rule):
			assert_true(met.has(item["form"]), "semaine %d : « %s » jamais joué" % [week_seed, item["form"]])


func _unique(values: Array) -> Array:
	var out: Array = []
	for value: Variant in values:
		if not out.has(value):
			out.append(value)
	return out


func test_the_same_sentence_never_comes_back_in_the_week() -> void:
	var rule_items: Dictionary = _rule_item_ids()
	for week_seed: int in WEEKS:
		var seen: Dictionary = {}
		for played: Dictionary in _play_week(week_seed):
			for id: String in played["item_ids"]:
				if not rule_items.has(id):
					continue
				assert_false(seen.has(id), "semaine %d : « %s » revient" % [week_seed, id])
				seen[id] = true


func test_each_round_lasts_10_to_15_minutes() -> void:
	for week_seed: int in WEEKS:
		var week: Array[Dictionary] = _play_week(week_seed)
		for round_index: int in ROUNDS:
			assert_between(week[round_index]["minutes"], 10.0, 15.0, "semaine %d, tournée %d : %.1f min" % [week_seed, round_index + 1, week[round_index]["minutes"]])


func test_every_person_of_both_verbs_is_met_over_the_week() -> void:
	var rule_items: Dictionary = _rule_item_ids()
	for week_seed: int in WEEKS:
		var met: Dictionary = {}
		for played: Dictionary in _play_week(week_seed):
			for id: String in played["item_ids"]:
				var item: Dictionary = rule_items.get(id, {})
				if item.has("form"):
					met[item["form"]] = true
				elif item.has("answer"):
					met[item["answer"]] = true
		for item: Dictionary in ConjugationChoice.items_from_rule(rule):
			assert_true(met.has(item["form"]), "semaine %d : « %s %s » (%s) jamais rencontré" % [week_seed, item["pronoun"], item["form"], item["infinitive"]])
