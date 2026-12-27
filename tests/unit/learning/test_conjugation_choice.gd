extends GutTest
## Logique pure de `wet_letter` : items d'une règle de conjugaison, bonne forme, intrus, syllabes ;
## et le choix du gabarit de règle par le planificateur.

const RULE_PATH: String = "res://data/rules/imparfait_2e_groupe.json"

var rule: Dictionary


func before_each() -> void:
	rule = JSON.parse_string(FileAccess.get_file_as_string(RULE_PATH))


func _item(id: String) -> Dictionary:
	for item: Dictionary in ConjugationChoice.items_from_rule(rule):
		if item["id"] == id:
			return item
	return {}


func test_items_come_from_the_rule_with_a_stable_id() -> void:
	var items: Array[Dictionary] = ConjugationChoice.items_from_rule(rule)
	assert_eq(items.size(), rule["items"].size())
	var item: Dictionary = _item("nous_finissions")
	assert_eq(item["rule_id"], "imparfait_2e_groupe")
	assert_eq(item["pronoun"], "nous")
	assert_eq(item["infinitive"], "finir")
	assert_eq(item["syllables"], PackedStringArray(["fi", "nis", "sions"]))
	assert_eq(item["explanation"], rule["explanation"])


func test_the_right_answer_is_among_the_choices_with_its_distractors() -> void:
	var q: Dictionary = ConjugationChoice.build(_item("nous_finissions"), 0, 3)
	assert_eq(q["answer"], "finissions")
	assert_eq(q["decoys"], PackedStringArray(["finissaient", "finissiez"]))
	var choices: Array = Array(q["choices"])
	choices.sort()
	assert_eq(choices, ["finissaient", "finissiez", "finissions"] as Array)
	assert_eq(q["phrase"], "nous finissions")


func test_the_prompt_never_gives_the_answer() -> void:
	var q: Dictionary = ConjugationChoice.build(_item("nous_finissions"), 0, 3)
	assert_eq(q["prompt"], "Le verbe finir, avec nous.")
	assert_false(str(q["prompt"]).contains("finissions"))
	assert_eq(q["sentence_blank"], "nous ___ (finir)")
	assert_eq(q["sentence_full"], "nous finissions")


func test_more_help_leaves_a_single_distractor() -> void:
	var q: Dictionary = ConjugationChoice.build(_item("nous_finissions"), 2, 3)
	assert_eq(q["decoys"], PackedStringArray(["finissaient"]))
	assert_eq(Array(q["choices"]).size(), 2)


func test_choices_are_shuffled_by_the_seed_and_stable_for_one_seed() -> void:
	var item: Dictionary = _item("nous_finissions")
	assert_eq(ConjugationChoice.build(item, 0, 5)["choices"], ConjugationChoice.build(item, 0, 5)["choices"])
	var orders: Dictionary = {}
	for seed: int in 12:
		orders[str(ConjugationChoice.build(item, 0, seed)["choices"])] = true
	assert_gt(orders.size(), 1, "la bonne forme ne tombe pas toujours au même endroit")


func test_a_distractor_equal_to_the_answer_is_dropped() -> void:
	var item: Dictionary = _item("nous_finissions").duplicate()
	item["distractors"] = PackedStringArray(["finissions", "finissaient", "finissaient"])
	var q: Dictionary = ConjugationChoice.build(item, 0, 1)
	assert_eq(q["decoys"], PackedStringArray(["finissaient"]))


func test_syllables_of_the_answer_are_the_items_and_distractors_are_split() -> void:
	var item: Dictionary = _item("nous_finissions")
	assert_eq(ConjugationChoice.syllables_of(item, "finissions"), PackedStringArray(["fi", "nis", "sions"]))
	var other: PackedStringArray = ConjugationChoice.syllables_of(item, "finissaient")
	assert_eq("".join(other), "finissaient")
	assert_gt(other.size(), 1)


func test_every_item_of_the_catalogue_rule_is_well_formed() -> void:
	for item: Dictionary in ConjugationChoice.items_from_rule(rule):
		assert_eq("".join(item["syllables"]), item["form"], "syllabes de %s" % item["id"])
		assert_false((item["distractors"] as PackedStringArray).has(item["form"]))
		assert_gt((item["distractors"] as PackedStringArray).size(), 0)


func test_rule_items_follow_the_domain_and_prefer_nothing_else() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2
	var items: Array = RoundBuilder.rule_items(rule, [], rng)
	assert_eq(items.size(), RoundBuilder.ITEMS_PER_DELIVERY)
	for item: Dictionary in items:
		assert_true(item.has("form"), "un item de conjugaison, pas de pluriel")


func test_the_catalogue_lists_the_templates_of_a_rule() -> void:
	assert_eq(RuleCatalog.templates_of("imparfait_2e_groupe"), PackedStringArray(["wet_letter"]))
	assert_eq(RuleCatalog.templates_of("pluriel_s_x"), PackedStringArray(["parcel_count"]))
	assert_true(RuleCatalog.templates_of("inconnue").is_empty())


func test_the_planner_gives_each_rule_its_own_template() -> void:
	var registry := ExerciseRegistry.create_default()
	var words: Array = []
	for text: String in ["chapeau", "gâteau", "bateau", "cadeau", "oiseau", "château"]:
		words.append({"id": text, "text": text, "syllables": [text]})
	for seed: int in 20:
		var plural: SessionPlan = SessionPlanner.make_plan(seed, "practice", words, {}, registry, "2026-12-21", "pluriel_s_x")
		assert_false(plural.templates().has("wet_letter"), "le pluriel ne se joue pas en lettre mouillée")
		var plan: SessionPlan = SessionPlanner.make_plan(seed, "practice", words, {}, registry, "2026-12-21", "imparfait_2e_groupe")
		assert_true(plan.templates().has("wet_letter"), "l'imparfait se joue en lettre mouillée (graine %d)" % seed)
		assert_false(plan.templates().has("parcel_count"))
		for delivery: Dictionary in plan.deliveries:
			if delivery["template"] == "wet_letter":
				assert_eq(delivery["items"], ["imparfait_2e_groupe"])


func test_a_round_on_the_imparfait_rule_delivers_its_items_to_wet_letter() -> void:
	var registry := ExerciseRegistry.create_default()
	var words: Array = []
	for text: String in ["chapeau", "gâteau", "bateau", "cadeau", "oiseau", "château"]:
		words.append({"id": text, "text": text, "syllables": [text]})
	for seed: int in 10:
		var plan: SessionPlan = SessionPlanner.make_plan(seed, "practice", words, {}, registry, "2026-12-21", "imparfait_2e_groupe")
		plan = SessionPlanner.fill_round(plan, words, {}, registry, RoundBuilder.ITEMS_PER_DELIVERY)
		var found: bool = false
		for step: Dictionary in RoundBuilder.steps(plan, words, rule, PackedStringArray(["A", "B", "C"])):
			if step["template"] == "wet_letter":
				found = true
				var request: ExerciseRequest = step["request"]
				assert_eq(request.items.size(), RoundBuilder.WET_LETTER_ITEMS, "une forme par personne")
				for item: Dictionary in request.items:
					assert_eq(item["rule_id"], "imparfait_2e_groupe")
		assert_true(found, "la livraison de règle joue wet_letter (graine %d)" % seed)
