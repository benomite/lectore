extends GutTest
## Logique pure de `missing_word` : les phrases à trou de la règle « être et avoir au présent »,
## leurs choix (a / est, a / à, est / et), leurs indices, et le planificateur qui les joue.

const RULE_ID: String = "etre_avoir_present"
const CONFUSED_PAIRS: Array = [["a", "est"], ["a", "à"], ["est", "et"]]
const VILLAGE: PackedStringArray = ["Papi Gaston", "Madame Farine", "Zoé", "Léon", "facteur", "boulangerie", "potager", "rivière", "poste"]

var rule: Dictionary


func before_each() -> void:
	rule = RuleCatalog.load_rule(RULE_ID)


func _words(texts: Array) -> Array:
	var out: Array = []
	for text: String in texts:
		out.append({"id": WeekImport.make_id(text), "text": text, "syllables": Syllabifier.split(text)})
	return out


func test_the_rule_is_played_by_the_missing_word_template_too() -> void:
	assert_true(RuleCatalog.templates_of(RULE_ID).has(MissingWord.TEMPLATE))
	assert_true(ExerciseRegistry.create_default().ids_for_stage("rule").has(MissingWord.TEMPLATE))
	assert_gte(MissingWord.items_from_rule(rule).size(), 9)


func test_every_sentence_has_one_gap_inside_it_and_the_confused_words_of_its_pair() -> void:
	var pairs_seen: Dictionary = {}
	var forms: Array = ConjugationChoice.items_from_rule(rule).map(func(i: Dictionary) -> String: return i["form"])
	for item: Dictionary in MissingWord.items_from_rule(rule):
		var text: String = item["text"]
		assert_eq(text.count(MissingWord.BLANK), 1, text)
		assert_false(text.begins_with(MissingWord.BLANK), "le trou n'ouvre jamais la phrase : %s" % text)
		var decoys: PackedStringArray = item["decoys"]
		assert_between(decoys.size(), 1, 2, text)
		assert_false(decoys.has(item["answer"]), text)
		for decoy: String in decoys:
			var pair: Array = [item["answer"], decoy]
			pair.sort()
			var between_forms_of_the_verbs: bool = forms.has(item["answer"]) and forms.has(decoy)
			assert_true(CONFUSED_PAIRS.has(pair) or between_forms_of_the_verbs, "%s : « %s / %s » est une confusion visée" % [text, item["answer"], decoy])
			pairs_seen[pair] = true
	for pair: Array in CONFUSED_PAIRS:
		assert_true(pairs_seen.has(pair), "a / est, a / à et est / et sont tous joués : %s" % [pair])


func test_some_sentences_offer_three_words() -> void:
	var with_three: Array = MissingWord.items_from_rule(rule).filter(func(i: Dictionary) -> bool: return (i["decoys"] as PackedStringArray).size() == 2)
	assert_gt(with_three.size(), 0)


func test_every_answer_has_its_hint_which_names_it() -> void:
	for item: Dictionary in MissingWord.items_from_rule(rule):
		var hint: String = item["hint"]
		assert_false(hint.is_empty(), item["text"])
		assert_string_contains(hint, "« %s »" % item["answer"], item["text"])
	assert_eq(_item_with("Papi Gaston ___ un grand potager.")["hint"], "On peut dire « avait » ? Alors c'est « a ».")


func test_every_sentence_tells_of_the_village_inhabitants_or_places() -> void:
	for item: Dictionary in MissingWord.items_from_rule(rule):
		assert_true(Array(VILLAGE).any(func(name: String) -> bool: return (item["text"] as String).contains(name)), item["text"])


func test_the_question_fills_the_gap_with_the_answer_and_reads_the_gap_in_suspense() -> void:
	var q: Dictionary = MissingWord.build(_item_with("Zoé ___ contente."), 0, 1)
	assert_eq(q["sentence_blank"], "Zoé ___ contente.")
	assert_eq(q["sentence_full"], "Zoé est contente.")
	assert_eq(q["prompt"], "Zoé … contente.")
	var choices: Array = Array(q["choices"])
	choices.sort()
	assert_eq(choices, ["a", "est"])


func test_more_help_leaves_one_decoy() -> void:
	var item: Dictionary = _item_with("Le facteur ___ un vélo rouge.")
	assert_eq((MissingWord.build(item, 0, 3)["choices"] as PackedStringArray).size(), 3)
	assert_eq((MissingWord.build(item, 2, 3)["choices"] as PackedStringArray).size(), 2)


func test_a_delivery_prefers_the_sentences_with_this_weeks_words() -> void:
	var words: Array = _words(["gâteau", "chapeau", "cheval", "cadeau"])
	for seed: int in 10:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed
		var items: Array = RoundBuilder.rule_items(rule, words, rng, MissingWord.TEMPLATE)
		assert_eq(items.size(), RoundBuilder.MISSING_WORD_ITEMS)
		for item: Dictionary in items.slice(0, RoundBuilder.ITEMS_PER_DELIVERY):
			var takes_one: bool = ["gateau", "chapeau", "cheval"].any(func(id: String) -> bool: return MissingWord.mentions(item, id))
			assert_true(takes_one, "%s prend un mot de la semaine (graine %d)" % [item["text"], seed])


func test_a_week_word_is_found_whole_in_the_sentence_never_inside_another_word() -> void:
	var item: Dictionary = _item_with("Le bateau de Léon ___ tout petit.")
	assert_true(MissingWord.mentions(item, "bateau"))
	assert_true(MissingWord.mentions(item, "petit"))
	assert_false(MissingWord.mentions(item, "eau"))


func test_the_planner_plays_the_missing_word_in_the_rounds_of_the_week_that_play_the_rule() -> void:
	var registry := ExerciseRegistry.create_default()
	var words: Array = _words(["chapeau", "gâteau", "bateau", "cadeau", "oiseau", "château"])
	# La semaine s'ouvre sur la lettre mouillée (#245) : la tournée suivante passe à la phrase à trou.
	var progress: Dictionary = {RULE_ID: {"history": [{"template": ConjugationChoice.TEMPLATE}]}}
	var rounds_with: Dictionary = {}
	for role: String in ["practice", "review"]:
		for seed: int in 20:
			var plan: SessionPlan = SessionPlanner.make_plan(seed, role, words, progress, registry, "2026-12-28", RULE_ID)
			plan = SessionPlanner.fill_round(plan, words, progress, registry, RoundBuilder.ITEMS_PER_DELIVERY)
			for step: Dictionary in RoundBuilder.steps(plan, words, rule, PackedStringArray(["A", "B", "C"])):
				if step["template"] != MissingWord.TEMPLATE:
					continue
				rounds_with[role] = true
				var request: ExerciseRequest = step["request"]
				assert_eq(request.items.size(), RoundBuilder.MISSING_WORD_ITEMS)
				for item: Dictionary in request.items:
					assert_eq(item["rule_id"], RULE_ID)
					assert_true((item["text"] as String).contains(MissingWord.BLANK))
	assert_true(rounds_with.has("practice"), "tournée 2 : la phrase à trou peut être tirée")
	assert_true(rounds_with.has("review"), "tournée de révision : la phrase à trou peut être tirée")


func test_other_rules_never_play_the_missing_word() -> void:
	var registry := ExerciseRegistry.create_default()
	var words: Array = _words(["chapeau", "gâteau", "bateau"])
	for rule_id: String in ["imparfait_2e_groupe", "pluriel_s_x"]:
		for seed: int in 20:
			var plan: SessionPlan = SessionPlanner.make_plan(seed, "practice", words, {}, registry, "2026-12-28", rule_id)
			assert_false(plan.templates().has(MissingWord.TEMPLATE), "%s (graine %d)" % [rule_id, seed])


func test_every_inhabitant_of_a_house_has_a_missing_word_context() -> void:
	var characters: Dictionary = ContextPicker.load_characters()
	for house: String in SessionDirector.HOUSES:
		var owner: String = ContextPicker.character_of(house, characters)
		var picked: Array[Dictionary] = ContextPicker.pick(PackedStringArray([MissingWord.TEMPLATE]), ContextPicker.load_contexts(), [], 1, PackedStringArray([owner]))
		assert_eq(picked[0].get("character", ""), owner, house)


func _item_with(text: String) -> Dictionary:
	for item: Dictionary in MissingWord.items_from_rule(rule):
		if item["text"] == text:
			return item
	return {}
